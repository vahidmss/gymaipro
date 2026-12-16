# ممیزی سیستم‌های مالی، یکپارچگی دیتابیس و جریان‌های بحرانی (Finance, DB, AI & Realtime)

> **امتیاز سیستم‌های مالی و یکپارچگی دیتابیس:** **5.5 / 10 — HARD NO-GO FOR REAL MONEY**  
> **امتیاز Edge / AI / Realtime:** **3.5 / 10 — HARD NO-GO**

بخش جدید `backend/src/modules/finance/` پایه طراحی ارزشمندی دارد (محاسبه قیمت سرورمحور، محافظ تغییر قیمت، کلید idempotency با SHA-256 `requestHash`، قیود `CHECK` و `ON DELETE RESTRICT` در جداول جدید)، اما **۴ نقص بحرانی (CRITICAL)** و **۵ نقص بالا (HIGH)** در چرخه مالی و دیتابیس و **۵ نقص بنیادین** در لایه AI/Cloudflare/SMS/Push/Chat قبل از ورود پول واقعی باید اصلاح شوند.

---

## ۱. یافته‌های بحرانی سیستم مالی و دیتابیس (C1 تا C4)

### C1 — خلق پول (Double-Spend)، دریافت برنامه رایگان و دورزدن فریز ادمین در `cancelPurchase()`
- **FACT:**
  - `backend/src/modules/finance/finance.service.ts:1084-1101` (`escrowAction`): عملیات `action: "release"` ادمین ردیف `TrainerPurchase` را آزاد کرده و `releaseMatured()` (`:883-918`) مبلغ `trainerAmountRial` را به `trainerFinanceAccount.balanceRial` اضافه و `releasedAt` را پر می‌کند، **بدون آنکه `programSentAt` را الزامی یا مقداردهی کند** (`admin_trainer_escrow_screen.dart:130` نیز دکمه آزادسازی زودهنگام را برای `in_platform` نمایش می‌دهد).
  - `finance.service.ts:807-870` (`cancelPurchase`): صرفاً `row.order.status !== "completed" || row.programSentAt || (actor === row.userId && (row.status === "active" || relation?.status === "ACCEPTED"))` را چک می‌کند؛ **هرگز `row.releasedAt`، `row.escrowStatus === "frozen"` و تحویل جزئی `metadata.deliveries` را چک نمی‌کند و هرگز از `trainerFinanceAccount.balanceRial` کسر نمی‌کند**.
  - `trainer-data.service.ts:46-68`: ورزشکار می‌تواند رابطه را یک‌طرفه `ended` (`TERMINATED`) کند. در خرید `package` نیز تحویل ۱ برنامه از ۲ برنامه (`finance.service.ts:658-669`) همچنان `programSentAt = null` باقی می‌گذارد.
- **INFERENCE (۳ سناریوی سوءاستفاده):**
  1. **چاپ پول مستقیم (زیان پلتفرم):** ادمین escrow تحویل‌نشده را زودتر آزاد می‌کند -> مربی ۱۰۰٪ سهمش را می‌گیرد -> مربی یا ورزشکار `cancel` می‌زند -> کیف‌پول ورزشکار نیز ۱۰۰٪ شارژ می‌شود بدون کسر از حساب مربی!
  2. **برنامه رایگان:** ورزشکار پکیج می‌خرد، مربی برنامه تمرینی را تحویل می‌دهد (`programSentAt` هنوز `null`)، ورزشکار رابطه را قطع کرده و `cancel` می‌زند -> هم برنامه تمرینی را نگه می‌دارد و هم ۱۰۰٪ وجه را پس می‌گیرد.
  3. **دورزدن فریز تقلب ادمین:** ادمین خرید مشکوک را `frozen` می‌کند، مربی با `cancel` فوراً پول را به کیف‌پول خریدار آزاد می‌کند.
- **RECOMMENDATION:** در `cancelPurchase()` هرگونه لغو را هنگام `row.releasedAt != null`، `row.escrowStatus IN ('frozen','withdrawable')`، `Object.keys(deliveries).length > 0` یا پذیرفته‌شدن قبلی رابطه (`relation?.startDate != null`) مسدود کنید. در `escrowAction("release")` نیز یا `programSentAt != null` را اجباری کنید یا به‌صورت اتمیک `programSentAt` و `status: "active"` را تنظیم کنید.

### C2 — گیر افتادن دائمی وجوه تسویه‌شده در زیبال + تقلب حذف برنامه پس از تحویل
- **FACT:**
  - `finance.service.ts:212-261` (`verifyTrack`): ابتدا `this.gateway.verify(trackId)` را بیرون تراکنش DB صدا می‌زند (بانک وجه را تسویه و کد `100` برمی‌گرداند)، سپس وارد تراکنش شده و `fulfill(tx, receipt)` را اجرا می‌کند.
  - در `fulfill()` (`:398-406`) برای `PROGRAM_RENEWAL` اگر `workoutProgram` پاک شده باشد `BadRequestException` پرتاب می‌شود و کل تراکنش Rollback می‌شود!
  - `client.service.ts:470-478` (`deleteProgram`): اجازه Hard-Delete برنامه تمرینی/غذایی را به مربی یا ورزشکار بدون چک کردن `TrainerPurchase` یا `FinanceOrder` می‌دهد (`programId` هیچ کلید خارجی در `schema.prisma:760,814` ندارد).
  - `zibal.gateway.ts:41-57` و `finance.service.ts:213-218`: اگر بعد از کد `100` سرور کرش کند، تلاش بعدی کد `201` (تاییدشده قبلی) می‌گیرد که ممکن است فیلد `amount` نداشته باشد؛ نبود fallback به `POST https://gateway.zibal.ir/v1/inquiry` باعث شکست دائمی `verified.amount !== row.amountRial` می‌شود.
- **INFERENCE:** پول از کارت بانکی کاربر کسر می‌شود اما هرگز نه برنامه فعال می‌شود و نه کیف‌پول شارژ می‌شود. همچنین مربی می‌تواند برنامه را تحویل دهد (تایمر escrow شروع شود) و بلافاصله با `DELETE /client/workout-programs/:id` برنامه خریداری‌شده ورزشکار را پاک کرده و کل پول را برداشت کند!
- **RECOMMENDATION:**
  1. خطاهای عدم امکان `fulfill` پس از تسویه زیبال را داخل تراکنش گرفته و وجه را خودکار به مسیر `late_payment_refund` (شارژ کیف‌پول) هدایت کنید.
  2. `ZibalGateway.inquiry(trackId)` را برای `result === 201` (وقتی `amount` نیست) پیاده‌سازی کنید (`status === 1 && amount === row.amountRial && orderId === row.id`).
  3. `deleteProgram` را به Soft-Archive تبدیل کرده و هرگونه حذف/آرشیو توسط مربی را برای برنامه‌های متصل به `TrainerPurchase` یا `FinanceOrder` معلق مسدود کنید.

### C3 — خطای ۱۰ برابری تومان/ریال در پنل کیف‌پول ادمین و شکست ۴۰۰ لیست کیف‌پول‌ها
- **FACT:**
  - `lib/admin/screens/admin_wallets_screen.dart:64,97,115-119,142,164,217-228`: فرم‌های ادمین برچسب «تومان» دارند، اما در `_adjustWalletBalance` فیلد را با `currentAvailableBalance` (**ریال**) پر می‌کنند، ورودی خام کاربر را مستقیم به `POST /finance/wallet/:owner/adjust` می‌فرستند که بک‌اند (`finance.resources.ts:895,930-937`) آن را **ریال** تفسیر می‌کند!
  - علاوه‌براین، `admin_service.dart:475` کوئری `GET /finance/resources/wallets?orderBy=balance&orderDir=desc` می‌فرستد که توسط `pageRows(results, q, ["id", "user_id"])` (`finance.resources.ts:295`) با `400` رد می‌شود و لیست کیف‌پول‌های ادمین همیشه خالی (`[]`) برمی‌گردد.
- **INFERENCE:** به‌محض رفع ۴۰۰ لیست کیف‌پول، هر شارژ دستی ادمین **۱۰ برابر کمتر** و هر تنظیم مستقیم موجودی **۹۰٪ موجودی کاربر را نابود** می‌کند!
- **RECOMMENDATION:** تغییر نام فیلد قرارداد به `amountRial`، ضرب صریح ورودی تومان در `10` (و تقسیم مقدار اولیه بر `10`) در `AdminWalletsScreen`، و مجاز کردن `"balance"` و `"available_balance"` در `pageRows`.

### C4 — قفل‌شدن دائمی حساب مربیان در سقف ۱ میلیارد ریال + سرریز `INT4`
- **FACT:**
  - تمام ستون‌های ریالی در `schema.prisma:762-855` از نوع ۳۲ بیتی `INTEGER` (حداکثر ~۲.۱۴ میلیارد ریال) هستند و `MAX_RIAL = 1_000_000_000` (۱۰۰ میلیون تومان) در `finance.rules.ts:4` تعریف شده است؛ در حالی که `client.service.ts:178` اجازه قیمت‌گذاری تا ۵۰۰ میلیون ریال برای هر فروش را می‌دهد!
  - `releaseMatured()` (`finance.service.ts:899`) چک `integer(account.balanceRial + amount)` را اجرا می‌کند و این تابع **قبل از بررسی موجودی** در `createPayout` (`:1157`)، `transferEarnings` (`:1333`)، `earnings` (`:947`) و روی کل مربیان در `refreshEscrow` (`:936-940`) اجرا می‌شود!
- **INFERENCE:** پس از تنها ۳ فروش سقف‌قیمت، مربی به محض عبور موجودی از ۱ میلیارد ریال با خطای `400` حتی از **برداشت پول برای پایین‌آوردن موجودی** نیز قفل دائمی می‌شود و هم‌زمان کل صفحه `escrow/overview` ادمین برای همه مربیان Rollback و از کار می‌افتد!
- **RECOMMENDATION:** مهاجرت تمام ستون‌های مالی به `BIGINT` ریال، حذف سقف `MAX_RIAL` از موجودی تجمعی `TrainerFinanceAccount.balanceRial` (حفظ سقف صرفاً روی مبلغ هر تراکنش)، و اجرای `refreshEscrow` در تراکنش‌های مجزا به ازای هر مربی.

---

## ۲. یافته‌های بالا و متوسط مالی و یکپارچگی دیتابیس (H1–H5، M1–M4)

| شناسه | یافته تاییدشده (`file:line`) | ریسک واقعی | اصلاح پیشنهادی |
|---|---|---|---|
| **H1** | `ZIBAL_MERCHANT_ID="zibal"` در `zibal.gateway.ts:8-15` و `payments.service.ts:12-14` در `production` مسدود نشده؛ `POST /api/payments/request` بدون `requestKey`/`MAX_RIAL`/`FinanceAudit`/`orderId` هنوز باز است (`admin-data.service.ts:364` هم `PaymentSession` را نمی‌شمارد) | ساخت نامحدود پول رایگان با مرچنت تست در تولید؛ دورزدن حسابرسی مالی و شکستن `walletRials` | خطای بوت روی `merchant === 'zibal'` در prod؛ حذف `POST /api/payments/request`؛ سخت‌گیری کامل روی callback legacy |
| **H2** | `wallets.balance` و `wallet_transactions.amount` از نوع `DOUBLE PRECISION` تومان (`schema.prisma:579-609`) بدون `CHECK (balance >= 0)`، با **`ON DELETE CASCADE`**، بدون `balanceBefore`/`balanceAfter` و بدون `TrainerLedgerEntry`؛ `seed.ts:66-68` موجودی ۱ میلیونی بدون تراکنش می‌سازد | حذف یک کاربر کل سابقه مالی او را پاک می‌کند؛ امکان drift دفترکل و خرابی `walletRials` با اعشار `<0.1` | مهاجرت Expand-Backfill-Switch-Drop به `BIGINT` ریال + `CHECK >= 0` + `ON DELETE RESTRICT` + جدول `TrainerLedgerEntry` + حذف `seed.ts` |
| **H3** | کلید idempotency در `lib/payment/services/finance_api.dart:66-100` ۱۵ دقیقه در `SharedPreferences` می‌ماند و پس از اتمام پرداخت مستقیم زیبال پاک نمی‌شود | تکرار پرداخت مشابه ظرف ۱۵ دقیقه در `payment_screen.dart:149` دیالوگ دروغین «خرید موفق» نشان می‌دهد و در `wallet_top_up_sheet.dart:108` کرش `StateError` می‌دهد | ذخیره `transaction_id` همراه کلید و پاک‌سازی آن در `PaymentDeeplinkService` و `PaymentResumeTracker` به محض دریافت وضعیت نهایی |
| **H4** | `coach_pro` تاریخ انقضای پیش‌تحویل `120` روز (`finance.service.ts:286`) دارد؛ حذف `feature` در `/functions/openai-chat` به `requireAiAccess` (`:1563`) می‌افتد که `entitlement_started` و `token_balance` را چک نمی‌کند (`token_balance` اصلاً در `consumeFeature` کسر نمی‌شود!) | تبدیل اشتراک ۳۳ روزه ۹۹ هزار تومانی به **۱۲۰ روز OpenAI نامحدود** با هزینه نامحدود دلاری | لیست سفید `feature` + الزام `entitlement_started` + پیش‌رزرو و تسویه `data.usage.total_tokens` در جدول مصرف AI |
| **H5** | قفل سراسری `pg_advisory_xact_lock(725310491)` (`finance.store.ts:24`) + حلقه `FinanceResources.wallet()` (`:227-294`) با ۱٬۰۰۰ تراکنش متوالی + `escrowOverview` | فریز شدن کل پرداخت‌های سایت هنگام بازکردن پنل کیف‌پول ادمین و خطای `P2028` | جایگزینی با سلسله‌مراتب قفل سطری (بخش ۳) + بازنویسی لیست کیف‌پول با `GROUP BY` SQL |
| **M1** | قراردادهای شکسته پنل ادمین (`admin_discount_codes_screen.dart:136` بدون `title`/`max_total_usage`/`status`؛ `admin_wallet_actions_screen.dart:167` فیلدهای ناموجود؛ `discount_service.dart:168` مرتب‌سازی `used_at` -> 400؛ `admin_financial_screen.dart:236` فرمت‌کردن `transaction_count` به‌عنوان تومان!) | ناتوانی ادمین در ساخت کد تخفیف و نمایش غلط آمار و لاگ‌های کیف‌پول | هم‌ترازی دقیق DTOها و نمایش عددی `transaction_count` |
| **M2** | دو منبع قیمت مربی: `TrainerDetail.{monthlyFee,...}` (`trainers.dto.ts:20` بدون `@Min(0)`) در برابر JSON `Profile.clientDetails` (`finance.catalog.ts:183`) + اختلاف سقف ۱ میلیارد (ذخیره) در برابر ۵۰۰ میلیون (خرید) | ربودن مرتب‌سازی `price_low` با عدد منفی؛ ذخیره پکیج‌های غیرقابل خرید | یکپارچه‌سازی قیمت‌ها در ستون‌های `BIGINT` روی `TrainerDetail` با `CHECK >= 0` |
| **M3** | ناتمام‌ماندن یکپارچگی `profile_id` vs `auth_id`: `auth.service.ts:217-227` هنوز `Profile.id !== User.id` می‌سازد و `GET /users/me` و `verify-otp` مقدار جدا برمی‌گردانند | عدم تطابق خاموش اگر کلاینتی `user.profile.id` را به `/finance/*` بفرستد | هم‌سان‌سازی `Profile.id = User.id` (یا کلید اصلی `userId`) |
| **M4** | ذخیره و نمایش plaintext شماره کارت ۱۶ رقمی (`FinancePayout.cardNumber`) + نبود FK روی `discountCodeId`, `trainerId`, `lastOrderId`, `reviewedBy` و نبود ایندکس روی `(status, expiresAt)` و `refNumber` | افشای PAN کاربران در صورت نشت دسترسی + کندی تسویه و مغایرت ارجاعی | رمزنگاری AES-256-GCM و ماسک PAN + افزودن FKهای `RESTRICT` و ایندکس‌های تطبیق بانکی |
| **Note** | نرخ کمیسیون پیش‌فرض `commission_percentage: 0` در `finance.catalog.ts:31` در تضاد با fallback `'20.0'` در `admin_commission_settings_screen.dart:56` | ریسک راه‌اندازی ناخواسته با کارمزد ۰٪ | تایید صریح محصول و همسان‌سازی پیش‌فرض |

---

## ۳. نقشه مهاجرت بدون توقف به `BIGINT` ریال و قفل سطری

1. **مهاجرت `BIGINT` ریال (Expand -> Backfill -> Switch -> Drop):**
   - افزودن `balanceRial BIGINT`, `amountRial BIGINT`, `balanceBeforeRial BIGINT`, `balanceAfterRial BIGINT`, `idempotencyKey TEXT` به `wallets`/`wallet_transactions` + `CHECK ("balanceRial" >= 0)` + `ON DELETE RESTRICT` + جدول `trainer_ledger_entries`.
   - Backfill از `ROUND(balance * 10)::BIGINT` همراه با اسکریپت بررسی تراز (هیچ اعشار `<0.1` تومان باقی نماند).
   - تغییر `FinanceStore` و تمام ستون‌های `Finance*` به `BIGINT` و حذف ستون‌های قدیمی `Float` و `POST /api/payments/request`.
2. **سلسله‌مراتب واحد قفل سطری (جایگزین `pg_advisory_xact_lock`):**
   - هر تراکنش مالی دقیقاً به این ترتیب قفل `SELECT ... FOR UPDATE` می‌گیرد: **(۱)** `users`/`wallets` (`userId ASC`) -> **(۲)** `trainer_finance_accounts` (`trainerId ASC`) -> **(۳)** `finance_discounts` (`id ASC` — فقط در صورت داشتن کد تخفیف، با جدول `discount_redemptions`) -> **(۴)** `finance_orders`/`trainer_purchases`/`finance_payouts` (`id ASC`).

---

## ۴. جریان‌های بحرانی AI، Cloudflare Relay، چت Realtime، SMS و Push/FCM

### الف) AI و Cloudflare OpenAI Relay (`cloudflare/openai-relay/` و `backend/src/modules/ai/`)
1. **قطعی ۱۰۰٪ میان NestJS و Cloudflare Worker:** Worker در `cloudflare/openai-relay/src/index.ts:37` هدر `X-Relay-Secret` می‌خواهد، ولی `backend/src/modules/ai/ai-proxy.ts:57-62` هرگز این هدر را نمی‌فرستد (فقط `Authorization: Bearer`) -> اتصال به Relay با `401` شکست می‌خورد!
2. **تضاد مدل‌ها:** `backend/.env.example:28` فقط `gpt-4o-mini` را مجاز کرده در حالی که فلاتر `gpt-4o` (`app_config.dart:155`) را هاردکد کرده -> خطای `400` روی تولید برنامه.
3. **باگ ایمنی سلامت (`dto.injuries`):** در `backend/src/modules/ai/ai.service.ts:96-109` فیلد `dto.injuries` دریافت می‌شود ولی **اصلاً داخل پرامپت گذاشته نمی‌شود**! همچنین `chatWithCoach` (`:68-71`) خطاهای `403`/`429` را می‌بلعد و پاسخ جعلی `201` برمی‌گرداند.
4. **Prompt Injection، PII پزشکی و سوءاستفاده هزینه:** `ai-proxy.ts:18` نقش‌های `system`/`developer` را از کلاینت می‌پذیرد؛ کاربر رایگان تا ۴۰ تماس روزانه (۱۰ `requestKey` × ۴ تماس × ۱۶٬۰۰۰ توکن) می‌تواند بزند؛ داده‌های پزشکی محرمانه (`medical_conditions`, `medications`, `bb_injury_details`) بدون سیاست نگهداری/رضایت به OpenAI ارسال و خام در `aiChatLog` ذخیره می‌شوند.

### ب) پیامک (SMS — `backend/src/modules/sms/sms.service.ts`)
- **باگ بحرانی شکست خاموش:** `sendPattern()` (`sms.service.ts:68-87`) روی هر HTTP 200 از Payamito بدون بررسی `response.data?.RetStatus` و `Value` مقدار `true` برمی‌گرداند! در صورت اتمام شارژ پنل یا خطای الگو، سیستم به دروغ «کد ارسال شد» برمی‌گرداند. همچنین کاراکتر `;` در پارامترها sanitize نمی‌شود و متدهای `notifyTrainerOfRequest` / `notifyUserOfPurchase` (`:108-117`) صفر مصرف‌کننده دارند.

### ج) پوش نوتیفیکیشن (FCM Push)
- **۱۰۰٪ پیاده‌سازی‌نشده در بک‌اند:** `firebase-admin` در `backend/package.json` نصب نیست و `backend/src/` هیچ کدی برای ارسال FCM ندارد (`secrets/firebase-service-account.json` محلی کاملاً بی‌استفاده است و `device_tokens` در `ClientDocument` هیچ مصرف‌کننده‌ای ندارند).
- **گزارش موفقیت دروغین در فلاتر:** فلاتر `POST /api/functions/send-notifications` را صدا می‌زند -> بک‌اند `404` می‌دهد -> `BackendFunctions.invoke` خطا را می‌گیرد و نمی‌اندازد -> `NotificationPushInvoker` (`notification_push_invoker.dart:17-21`) بدون چک `status` مقدار `true` برمی‌گرداند!

### د) چت Realtime (`Socket.IO`)
- `ChatGateway` (`chat.gateway.ts:19-28,51,73-93,182-188`): CORS wildcard (`'*'`)، پذیرش JWT در query string، عدم بررسی انقضای توکن پس از handshake، نبود `@socket.io/redis-adapter`، پخش سراسری `presence_update` ($O(N^2)$) به تمام کاربران آنلاین، و ۱٬۰۰۱ کوئری در `GET /chat/conversations` (`chat.service.ts:41-88`). در فلاتر (`socket_service.dart:45-47`) نیز فقط `['websocket']` بدون fallback پولینگ تنظیم شده و هنگام انقضای توکن در پس‌زمینه با توکن کهنه در حلقه اتصال مجدد می‌ماند.
