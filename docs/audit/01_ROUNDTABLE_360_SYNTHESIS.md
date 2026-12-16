# صورت‌جلسه میزگرد تخصصی ۳۶۰ درجه (Roundtable Minutes & Consensus)

این سند حاصل **دو دور کار تیمی هماهنگ (Phase 1: ممیزی مستقل عمیق + Phase 2: راستی‌آزمایی متقابل و چالش بین‌تخصصی)** میان ۵ ایجنت متخصص ارشد (Principal Level) و هماهنگ‌کننده مرکزی است. هدف میزگرد حذف کامل خطاهای مثبت کاذب (False Positives)، کشف زنجیره‌های آسیب‌پذیری بین‌ماژولی و رسیدن به یک نقشه راه واحد و هم‌امضا بوده است.

---

## ۱. اعضای میزگرد و حوزه‌های مسئولیت

| متخصص | حوزه ممیزی | امتیاز اولیه -> نهایی | تغییر در میزگرد و علت |
|---|---|---|---|
| **۱. Principal Security Red-Team Auditor** | Auth/JWT/OTP، RBAC/IDOR، اسرار و گیت، APK/Web/WS، Cloudflare | `5.8` -> **`4.2 / 10`** | کاهش پس از تایید قطعی ثبت `Secret.docx` در `origin/main`، بای‌پس `ZIBAL_MERCHANT_ID="zibal"`، دورزدن فریز escrow در `cancelPurchase` و سطح سوءاستفاده `AiProxyService` |
| **۲. Principal Backend Architect** | NestJS (۱۷ ماژول)، DTOها، جداسازی از فلاتر، N+1، قفل‌ها، مقیاس‌پذیری | Prod `3.5` -> **`3.0 / 10`** (تمیزی `4.0`، استقلال `3.5`) | کاهش پس از تایید بای‌پس moderation در `catalog-write.ts:55`، نشت VPS در `debug-accounts.ts`، باگ `RetStatus` پیامک و نبود کامل FCM |
| **۳. Principal Financial & DB Engineer** | Prisma Schema، مایگریشن‌ها، Wallet/Finance/Payments/Escrow/Payout، کلاینت مالی | **`5.5 / 10`** (ثابت — NO-GO) | تایید قفل‌گذاری سطری مشترک با بک‌اند و قانون یکپارچه سهمیه توکن AI با تیم Edge/AI |
| **۴. Principal Flutter & Decoupling Architect** | ۱٬۱۶۹ فایل Dart، جداسازی از بک‌اند، قراردادهای API، `main.dart`، وب/موبایل | جداسازی **`4.5`** / کیفیت **`5.5 / 10`** | احصای دقیق ۰ مصرف‌کننده برای ۶ روت قدیمی بک‌اند و ۳۶ فایل وابسته به لایه shim |
| **۵. Principal Edge / AI / Realtime & DevOps** | Cloudflare Worker، AI، Socket.IO، SMS/FCM، اسکریپت‌های بیلد، CI/CD، مستندات | Edge/AI **`3.5`** / DevOps `3.0` -> **`3.5 / 10`** | افزایش `0.5` در DevOps بابت بیس‌لاین سبز تست‌ها (۵۷۱+۲۲) و تمیز بودن تاریخچه گیت برای `.env`/کی‌استور، اما همچنان NO-GO |

---

## ۲. گزارش راستی‌آزمایی متقابل (Cross-Examination & Zero False Positives)

در دور دوم میزگرد، هر چالشی که یک متخصص درباره حوزه متخصص دیگر مطرح کرد مستقیماً در سورس‌کد راستی‌آزمایی شد:

### الف) موارد تاییدشده به‌عنوان «امن / بدون False Positive» (حذف‌شده از ریسک‌ها)
1. **RBAC روی `/api/finance/resources/:kind` (`finance.controller.ts:272-352`) — CONFIRMED SAFE:**  
   توسط هر دو متخصص امنیت و مالی به‌طور مستقل در کد بررسی شد: `discount_codes` (`finance.resources.ts:681-683`) و `commission_settings`/`ai_coach_plan_prices` (`finance.catalog.ts:275-277`) کنترل `store.admin(actor)` را هم قبل از تراکنش و هم داخل تراکنش اعمال می‌کنند؛ عملیات نوشتن روی `wallets` با `403` رد می‌شود. *(مشکل واقعی در این بخش، خطای قراردادی DTO در صفحات ادمین فلاتر است، نه نبود RBAC.)*
2. **پرداخت با دیپ‌لینک (`lib/payment/services/payment_deeplink_service.dart:227`) — CONFIRMED SAFE:**  
   کلاینت به پارامتر `status=success` در URL دیپ‌لینک اعتماد نمی‌کند و همیشه از طریق `FinanceApi.verify` از سرور استعلام می‌گیرد.
3. **رندر HTML مقالات (`lib/academy/widgets/article_content.dart:24-122`) — CONFIRMED SAFE:**  
   از `flutter_html` (درخت ویجت نیتیو، بدون اجرای JavaScript) استفاده می‌کند و `onLinkTap` را به `launchUrl` وصل نکرده است.
4. **فایل‌های `.env`، `key.properties` و `firebase-service-account.json` در تاریخچه گیت — CONFIRMED CLEAN:**  
   بررسی کامل `git log --all --name-only` ثابت کرد این فایل‌ها هرگز کامیت نشده‌اند (برخلاف `Secret.docx` که در کامیت `b0b3c5055` ثبت شده است).
5. **عدم وجود XSS ذخیره‌شده در آپلود صوت/ویدیو (`storage.controller.ts:29-31`) — PARTIALLY MITIGATED:**  
   اگرچه `.mp4/.mov/.mp3/.wav` بررسی magic-byte ندارند، ولی هدر `MIME[ext]` ثابت سرور + `X-Content-Type-Options: nosniff` مانع XSS مستقیم در مرورگرهای مدرن می‌شود (همچنان نیاز به بررسی هدر باینری برای جلوگیری از میزبانی فایل‌های دلخواه ۲۵ مگابایتی وجود دارد).

### ب) کشفیات و زنجیره‌های ریسک جدید حاصل از هم‌افزایی میزگرد
1. **زنجیره تصرف کامل پلتفرم + نصب APK مخرب (Security + Flutter + DevOps):**  
   `JWT_REFRESH_SECRET` بدون `getOrThrow` (`auth.service.ts:275`) یا `devCode` در محیط غیر-production (`auth.service.ts:98`) -> تصرف اکانت ادمین -> تغییر `update_url` در `app_runtime_controls` همراه با `force_update: true` -> دانلود APK دلخواه بدون HTTPS/allowlist/SHA-256 توسط `ApkInstallService` (`REQUEST_INSTALL_PACKAGES` + `usesCleartextTraffic="true"`).
2. **زنجیره چاپ پول + حذف برنامه خریداری‌شده + گیر افتادن وجه بانکی (Finance + Security + Backend):**  
   - `cancelPurchase()` (`finance.service.ts:807-870`) فیلدهای `releasedAt`، `escrowStatus === 'frozen'` و `metadata.deliveries` را چک نمی‌کند -> هم مربی پول را نگه می‌دارد و هم کیف‌پول ورزشکار شارژ می‌شود!
   - `deleteProgram()` (`client.service.ts:470-479`) بدون بررسی `TrainerPurchase` یا `FinanceOrder` فعال، برنامه را Hard-Delete می‌کند -> مربی پس از تحویل برنامه می‌تواند آن را پاک کند و پول را بگیرد، یا در حین تمدید (`PROGRAM_RENEWAL`) باعث کرش `fulfill()` و گیر افتادن دائمی وجه کسرشده در زیبال شود!
3. **زنجیره دورزدن کلید و هزینه OpenAI (Edge/AI + Finance + Flutter + Security):**  
   - در فلاتر `OPENAI_USE_PROXY` به‌طور پیش‌فرض `false` است -> در بیلد بدون فلگ یا با `OPENAI_API_KEY`، کلید در کلاینت لو می‌رود.
   - اگر هم پروکسی فعال شود، ارسال درخواست بدون فیلد `feature` به `/api/functions/openai-chat` به شاخه `requireAiAccess` می‌افتد که `entitlement_started` را چک نمی‌کند -> پلن ۳۳ روزه `coach_pro` تبدیل به **۱۲۰ روز OpenAI نامحدود** می‌شود!
   - علاوه‌براین، `backend/src/modules/ai/ai-proxy.ts` هرگز هدر `X-Relay-Secret` را نمی‌فرستد، بنابراین اتصال آن به `cloudflare/openai-relay` صددرصد با خطای `401` شکست می‌خورد!
4. **کشف لبه پنهان در `debug-accounts.ts:15-24` (Backend + Security):**  
   بررسی دور اول این ماژول را امن تشخیص داد، اما متخصص بک‌اند در دور دوم ثابت کرد روی یک VPS واقعی پشت Nginx (`HOST=127.0.0.1`) با PostgreSQL محلی (`127.0.0.1/GymAI`)، اگر صرفاً `NODE_ENV=development` و `SMS_TRANSPORT=console` نشت کنند، هر ۵ شرط برقرار می‌شود! نتیجه میزگرد: افزودن فلگ صریح `ENABLE_LOCAL_DEBUG_ACCOUNTS=true` (fail-closed) + ابطال در صورت وجود هر متغیر تولیدی (`CORS_ORIGINS`, `PAYMENTS_ENABLED`, `SMS_API_USERNAME`).
5. **کشف ۶ روت قدیمی بدون هیچ مصرف‌کننده در فلاتر (Flutter + Backend + Security):**  
   متخصص فلاتر با اسکن ۱٬۱۶۹ فایل تایید کرد هیچ جای فلاتر روت‌های `POST /workouts/exercises/custom`، `POST /nutrition/foods`، `GET /users/search`، `/workouts/programs*`، `/nutrition/plans*` و `POST /payments/request` را صدا نمی‌زند! یعنی مهم‌ترین شکاف‌های RBAC/نشت PII و دوگانگی پرداخت را می‌توان **همین امروز بدون هیچ تغییری در فلاتر حذف یا قفل کرد**.
6. **تایید شکستگی Flutter Web/PWA (Flutter + DevOps):**  
   وجود ۳۵ فایل با `import 'dart:io'` بدون شرط + تبدیل تمام URLهای رسانه به مسیر مرده `/functions/v1/music-proxy` همراه با باگ `apikey=apiBaseUrl` در `web_proxy_url.dart:26-43` ثابت کرد انتشار وب باید تا پس از اصلاح این دو محور به تعویق بیفتد و تمرکز نسخه اول روی اندروید امن باشد.

---

## ۳. تصمیمات معماری هم‌امضا (Co-Signed Architectural Decisions)

### تصمیم ۱ — سلسله‌مراتب قفل‌گذاری سطری (حذف کامل قفل سراسری `pg_advisory_xact_lock`)
برای جلوگیری مطلق از Deadlock پس از حذف `pg_advisory_xact_lock(725310491)` (`finance.store.ts:24`)، هر ۵ متخصص روی **یک ترتیب قفل واحد و اجباری** در کل `FinanceStore` به اجماع رسیدند:
1. **`users` / `wallets`** (مرتب‌شده بر اساس `userId ASC` با `SELECT ... FOR UPDATE`)
2. **`trainer_finance_accounts`** (مرتب‌شده بر اساس `trainerId ASC` با `SELECT ... FOR UPDATE`)
3. **`finance_discounts`** (فقط در صورت استفاده از کد تخفیف، بر اساس `id ASC` — کوتاه‌ترین زمان نگهداری قفل روی ردیف مشترک کد تخفیف!)
4. **`finance_orders` / `trainer_purchases` / `finance_payouts`** (بر اساس `id ASC`)

*علاوه بر این:* خارج کردن `releaseMatured` از اندپوینت‌های خواندنی (`GET /finance/earnings/:trainer` و لیست کیف‌پول‌های ادمین) و انتقال آن به Worker زمان‌بندی‌شده با تراکنش جداگانه برای هر مربی + قفل تک‌مربی هنگام `createPayout`/`transferEarnings`.

### تصمیم ۲ — معماری واحد و ضدتقلب AI (`Flutter -> NestJS -> Cloudflare Relay -> OpenAI`)
- حذف کامل `OPENAI_API_KEY` و تماس مستقیم OpenAI از فلاتر (`openaiUseProxy = true` اجباری).
- ممنوعیت ارسال نقش‌های `system` و `developer` از سمت کلاینت به `/api/functions/openai-chat` و جایگزینی با لیست سفید `feature` (`coach_chat | progress_analysis | program_generation`).
- **الگوی رزرو و تسویه توکن (Pre-Reserve + Reconcile):** پیش‌رزرو `max_completion_tokens` سقفی (۱٬۲۰۰ / ۲٬۰۰۰ / ۴٬۰۰۰ بر اساس feature) قبل از تماس با OpenAI و کسر مصرف واقعی `data.usage.total_tokens` پس از پاسخ در جدول `AiUsageLedger`/`FeatureUsage` (بستن کامل حفره ۱۲۰ روزه و ۴۰ تماس رایگان در روز).
- قفل کردن `cloudflare/openai-relay` فقط روی `POST /v1/chat/completions`، حذف CORS `*`، بررسی constant-time برای `X-Relay-Secret`، لیست سفید IP سرور ایران، و ارسال هدر `X-Relay-Secret` از NestJS.

### تصمیم ۳ — واحد پولی و یکپارچگی دیتابیس (مهاجرت Zero-Downtime به `BIGINT` ریال)
- فاز ۱ (Expand): افزودن ستون‌های `balanceRial BIGINT`، `amountRial BIGINT`، `balanceBeforeRial`، `balanceAfterRial`، `CHECK ("balanceRial" >= 0)`، کلیدهای `ON DELETE RESTRICT` و جدول `TrainerLedgerEntry`.
- فاز ۲ (Backfill + Reconcile): تبدیل `ROUND(balance * 10)::BIGINT` همراه با چک تراز کل دفتر.
- فاز ۳ (Switch + Drop): سوییچ `FinanceStore` به `BIGINT` ریال، حذف مسیر `POST /api/payments/request` و متدهای نوشتن `WalletService` و حذف سقف ۱ میلیارد ریال روی موجودی تجمعی مربی.

### تصمیم ۴ — توپولوژی هدف تولید (Target Production Architecture)

```mermaid
flowchart TB
    Client["Mobile App (Android/iOS) + Web PWA (پس از اصلاح dart:io)"]
    Edge["Edge Nginx / Reverse Proxy (TLS 1.3, HSTS, CSP, Rate-Limit)"]
    DocsBlock["/api/docs -> 404 در Production"]
    CDN["dl.gymaipro.ir (Nginx server{} CORS Allowlist)"]

    subgraph BackendCluster["Stateless NestJS Backend Replicas (Docker, Node LTS)"]
        API["REST API + ValidationPipe + Helmet + Global APP_GUARD"]
        WS["Socket.IO Gateway (/chat, CORS Allowlist)"]
        Worker["Async Workers (BullMQ: FCM Push, Escrow Release, Broadcasts)"]
    end

    PgBouncer["PgBouncer (Transaction Pooling)"]
    PG[("PostgreSQL (BIGINT Rials, Row Locks, RESTRICT FKs)")]
    Redis[("Redis Cluster (Socket.IO Adapter, Throttler, AI Quotas, BullMQ)")]
    S3[("MinIO / S3 Object Storage (Presigned URLs)")]
    FCM["Firebase Cloud Messaging (firebase-admin)"]
    Zibal["Zibal Payment Gateway (/api/payments/callback/zibal)"]
    SMS["Payamito SMS (RetStatus Verified)"]
    CF["Cloudflare Worker Relay (IP Allowlist + timingSafeEqual + /v1/chat/completions)"]
    OpenAI["OpenAI API"]

    Client -->|"HTTPS / WSS"| Edge
    Edge --> DocsBlock
    Edge --> API
    Edge --> WS
    Client --> CDN --> S3
    API --> PgBouncer --> PG
    API --> Redis
    WS --> Redis
    Worker --> Redis
    Worker --> PgBouncer
    Worker --> FCM
    API --> S3
    API --> Zibal
    API --> SMS
    API -->|"X-Relay-Secret"| CF --> OpenAI
```

---

## ۴. دروازه قطعی خروج از وضعیت NO-GO (Co-Signed P0 Release Gate)

تا زمانی که **تمام ۱۰ بند زیر** تیک نخورده و تست نشده باشند، انتشار نسخه عمومی با پول و کاربر واقعی **ممنوع (HARD NO-GO)** است:

1. **پاسخ حادثه `Secret.docx`:** تغییر (Rotate) تمامی رمزها، کلیدهای API، توکن‌ها و دسترسی‌های SSH/DB ثبت‌شده در `Secret.docx`، پاک‌سازی کامل از تاریخچه گیت (`git filter-repo`) و افزودن به `.gitignore`.
2. **امنیت Auth و Fail-Fast بوت:** حذف کامل fallbackهای هاردکد `JWT_SECRET`/`JWT_REFRESH_SECRET`، اعتبارسنجی Zod در استارتاپ، محدودسازی fail-closed برای `devCode` و `debug-accounts.ts`، رد قطعی `ZIBAL_MERCHANT_ID="zibal"` در `production`.
3. **Throttling، OTP Lockout و ابطال توکن:** نصب `@nestjs/throttler` (سراسری + محدودیت شدید OTP)، سقف ۵ تلاش برای OTP + باطل کردن OTP قبلی، کوتاه‌کردن Access TTL به ۱۵ دقیقه + ذخیره و چرخش Refresh Token در DB + پیاده‌سازی `POST /auth/logout` و چک `RetStatus` پیامک Payamito.
4. **بستن حفره‌های مالی C1 تا C4:** اصلاح `cancelPurchase()` (چک `releasedAt`, `frozen`, `deliveries`)، حفاظت `verifyTrack()` با fallback `late_payment_refund` و `/v1/inquiry` برای کد `201`، جلوگیری از Hard-Delete برنامه‌های خریداری‌شده (`deleteProgram`)، اصلاح باگ ۱۰ برابری تومان/ریال و `orderBy=balance` در پنل ادمین، رفع قفل ۱ میلیارد ریال و شروع مهاجرت `BIGINT` ریال.
5. **بستن حفره DoS و قفل سراسری:** جایگزینی کوئری ۷٬۰۰۱تایی `/api/gamification/leaderboard` با کوئری ایندکس‌شده/کش‌شده؛ جایگزینی `pg_advisory_xact_lock(725310491)` با قفل‌های سطری طبق سلسله‌مراتب تصمیم ۱.
6. **بستن حفره‌های RBAC و کاتالوگ:** فعال‌سازی `JwtAuthGuard` به‌صورت `APP_GUARD`، حذف ۶ روت قدیمی بدون مصرف‌کننده، الزام `approved === true` در `catalog-write.ts:55` و `client.service.ts:215` و فیلتر `GET /workouts/exercises`.
7. **امن‌سازی کامل AI و Cloudflare Relay:** اجباری کردن `OPENAI_USE_PROXY=true`، حذف کلیدهای `OPENAI_API_KEY`/`SMS_API_*`/`ZIBAL_*` از فلاتر، بستن بای‌پس ۱۲۰ روزه `requireAiAccess`، حذف نقش‌های `system`/`developer` از ورودی کلاینت، افزودن `dto.injuries` به پرامپت تمرین، و هم‌ترازی `X-Relay-Secret` + قفل‌کردن Cloudflare Worker.
8. **امن‌سازی موبایل و کلاینت:** انتقال توکن‌ها به `flutter_secure_storage`، اصلاح `BackendSession.isExpired` و انتشار `onAuthStateChange`، حذف `usesCleartextTraffic="true"` از بیلد پروداکشن و افزودن `allowBackup="false"`، امضا/چک‌سام SHA-256 و HTTPS برای `ApkInstallService`، حذف پیش‌فرض `10.0.2.2:3001` در Release، پاک‌کردن `finance_intent_*` پس از دریافت رسید نهایی، ثبت `finance_changed` در `SocketService` و اصلاح ۴۰۰ `friendship_requests`.
9. **هاردنینگ HTTP/WS و اسرار بانکی:** غیرفعال‌کردن Swagger در `production`، نصب `helmet()`، اعمال `CORS_ORIGINS` روی `ChatGateway` و حذف JWT از Query String، رمزنگاری/ماسک کردن شماره کارت ۱۶ رقمی (`FinancePayout.cardNumber`).
10. **استقلال و آمادگی پایه عملیات:** جداسازی تست بک‌اند از `../lib/`، پاک‌سازی ۷۴۸ مگابایت NDK از `backend/.local/`، افزودن `app.enableShutdownHooks()`، ایجاد `backend/Dockerfile` و CI پایه (`gitleaks` + build + test).
