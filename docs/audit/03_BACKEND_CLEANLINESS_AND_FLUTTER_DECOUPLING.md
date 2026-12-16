# ممیزی تمیزی بک‌اند و جداسازی از فلاتر (Backend Cleanliness & Flutter Decoupling)

> **امتیازات نهایی هم‌امضا:**  
> - **تمیزی معماری بک‌اند (Backend Cleanliness):** **4.0 / 10**  
> - **استقلال بک‌اند از فلاتر (Backend <-> Flutter Decoupling):** **3.5 / 10 (بک‌اند)** · **4.5 / 10 (فلاتر)** -> **4.0 / 10 ترکیبی**  
> - **آمادگی تولید بک‌اند (Production Readiness):** **3.0 / 10**

این سند پاسخ دقیق، مستند و مبتنی بر شواهد کد به مهم‌ترین خواسته معماری پروژه است: **«بک‌اند چقدر تمیز و جدا از فلاتر است و دقیقاً چگونه آن را به یک سرویس مستقل، استاندارد و Enterprise تبدیل کنیم؟»**

---

## ۱. کالبدشکافی وضعیت فعلی: «مونولیت دو-نسلی (Two-Era Hybrid Monolith)»

بک‌اند `d:\gymaipro\backend` شامل **۹۶ فایل TypeScript (۱۱٬۳۱۳ خط کد)** در **۱۷ ماژول NestJS** است (`admin`, `ai`, `auth`, `chat`, `client`, `finance`, `gamification`, `notifications`, `nutrition`, `payments`, `sms`, `social`, `storage`, `trainers`, `users`, `wallet`, `workouts`).

مشکل بنیادین معماری این است که **دو نسل کاملاً متفاوت API** روی یکدیگر سوار شده‌اند:
- **نسل ۱ (اسکلت REST اولیه):** `users`, `workouts`, `nutrition`, `trainers`, `wallet`, `payments`, `gamification`, `admin`, `ai`. بسیاری از روت‌های این نسل دیگر توسط فلاتر صدا زده نمی‌شوند، اما هنوز مانت شده‌اند و در مواردی بدون RBAC یا با نشت PII باز مانده‌اند.
- **نسل ۲ (لایه شبیه‌ساز PostgREST/Supabase + WordPress):** `client/*`, `finance/resources/*`, `admin-data/*`, `functions/openai-chat`, `ranking.service.ts`. این لایه برای مهاجرت سریع فلاتر از Supabase/WordPress بدون بازنویسی کلاینت ساخته شد و کل سبک طراحی بک‌اند را به ساختار کلاینت فلاتر گره زد.

```mermaid
flowchart LR
    subgraph Current["وضعیت فعلی (Coupled & Two-Era)"]
        FL["Flutter App (1,169 files)"]
        Bridge["app_api_bridge.dart (1,305L)<br/>350+ .from(table) calls"]
        WP["Direct WordPress / HTML Scrape<br/>(27 files)"]
        DirectAI["Direct OpenAI + Native SMS<br/>(openaiUseProxy=false)"]
        DeadFn["5 Dead /functions/* (404)"]

        subgraph BE["backend/ (Coupled to ../lib/)"]
            Shim["PostgREST/WP Shim<br/>/client/data/:kind<br/>/finance/resources/:kind"]
            Legacy["Legacy REST (6 dead routes)"]
            GlobalLock["Global pg_advisory_xact_lock"]
            Disk[".local/uploads + 748MB NDK"]
        end

        FL --> Bridge --> Shim --> GlobalLock
        FL --> WP
        FL --> DirectAI
        FL --> DeadFn
        BE -. "test/seed reads ../lib/*" .-> FL
    end
```

---

## ۲. ماتریس وابستگی‌های سخت (چرا بک‌اند هنوز مستقل از فلاتر نیست؟)

### الف) وابستگی‌های فایل‌سیستم و مخزن (Repo/Build Coupling)
| فایل در `backend/` | وابستگی به خارج از `backend/` | اثر واقعی |
|---|---|---|
| `backend/test/debug-accounts.test.cjs:20` | `fs.readFileSync('../lib/debug/debug_test_accounts.dart')` | اجرای `npm test` در کانتینر یا مخزن مستقل بک‌اند با `ENOENT` کرش می‌کند |
| `backend/prisma/seed.ts:136-137,192` | خواندن `../../v36_data.json` و `../../lib/services/{exercises,foods}_bulk_meta.json` | تضاد با `bootstrap.ts` + وابستگی به سورس فلاتر + ساخت موجودی صوری `1,000,000` تومان بدون تراکنش |
| `backend/scripts/prepare-catalog-snapshot.cjs:23` | خواندن `../lib/services/foods_bulk_meta.json` | اسکریپت دیتای بک‌اند وابسته به دارایی داخل `lib/` |
| `backend/scripts/smoke-integration.cjs:63` | خواندن `../../.local/integration-audit/starter-fixture.json` | وابستگی به تولید فیکسچر توسط Dart |
| `backend/.local/` | نگهداری **۷۴۸+ مگابایت** `android-ndk-r28c-windows.zip`، لاگ‌های Dart و اسکرین‌شات‌های فلاتر | آلودگی شدید پوشه بک‌اند و خطر ورود به build context داکر |
| `backend/src/modules/gamification/ranking.service.ts:9` | `fs.readFileSync(path.join(__dirname, '../../..', 'prisma/data/achievements.json'))` | شکستن دیپلوی production اگر فقط `dist/` بسته‌بندی شود |
| ریشه `backend/` | نبود `backend/Dockerfile`، `.dockerignore` و `backend/.gitignore` | عدم امکان بیلد و انتشار مستقل |

### ب) وابستگی‌های پروتکلی و قراردادی (Protocol & Contract Coupling)
1. **تقلید PostgREST/Supabase در بک‌اند:** پارامترهای `_or=username.ilike.%x%`, `field_in`, `field_neq`, `field_not_is`, `on_conflict` در `client.service.ts`, `personal-data.service.ts`, `community-data.service.ts`, `finance.rules.ts`؛ اندپوینت‌های جدولی عام (`/client/data/:kind` با ۱۶ جدول، `/client/community/:kind` با ۱۱ جدول، `/finance/resources/:kind`) و تقلید Edge Function (`/api/functions/openai-chat`)؛ بازگرداندن فیلدهای legacy مثل `auth_user_id` و `profiles: {}`.
2. **تقلید WordPress WP-JSON در بک‌اند:** `client.service.ts:236-240` غذاها را با ساختار `{ title: { rendered }, featured_image, meta: { calories, ... } }` برمی‌گرداند و `common/food-stats.ts:2-14` فیلدهای ACF وردپرس را پارس می‌کند.
3. **پخته‌شدن عادت‌های خاص فلاتر داخل بک‌اند:**
   - چک هاردکد `program.starter_version !== 7` در `client.service.ts:245`.
   - هاردکد دیپ‌لینک `gymaipro://` همراه با ۳ نام تکراری پارامتر (`transaction_id`, `orderId`, `session_id`) در `payments.service.ts:52-56`.
   - تکرار چندگانه کلیدها در پاسخ‌ها برای راضی‌کردن پارسرهای ناسازگار فلاتر (`earnings_status` + `escrow_status` + `earnings_escrow_status`؛ `points` + `total_points`؛ هم‌زمان camelCase و snake_case در `chat.service.ts:29-61`).
   - تنظیم `maxWait: 10000` در `prisma.service.ts:10-14` با کامنت «چون بیلد محلی فلاتر CPU را اشباع می‌کند».
4. **دور زدن بک‌اند از سمت فلاتر:**
   - ۲۷ فایل فلاتر (۱۶۶ ارجاع) مستقیماً به WordPress متصل‌اند (`article_service.dart`, `fitness_legend_service.dart`, `motivational_video_service.dart` با HTML scraping و `admin/services/exercise_sync_service.dart` به‌عنوان ETL روی گوشی ادمین!).
   - تماس مستقیم با OpenAI (پیش‌فرض `openaiUseProxy = false`)، تماس مستقیم پیامک Payamak در موبایل نیتیو (`PatternSmsService`)، `ipapi.co/json/` و `firebaseinstallations.googleapis.com`.
   - ۵ مسیر `/api/functions/*` که فلاتر صدا می‌زند روی بک‌اند ۴۰۴ هستند (`send-program-sms`, `send-notifications`, `send-chat-notification`, `alert-client-crash`, `music-proxy`).

---

## ۳. نقشه اشکالات تمیزی داخلی بک‌اند (Cleanliness & Architecture Debt)

1. **۷۶.۱٪ هندلرهای نوشتن بدون DTO تایپ‌شده:** از ۹۲ پارامتر `@Body()` در کل بک‌اند، **۷۰ مورد** از `any` یا `Record<string, any/unknown>` استفاده می‌کنند (از جمله ۲۱/۲۱ در `finance.controller.ts` و ۱۰/۱۰ در `trainer-data.controller.ts`). در نتیجه `ValidationPipe` (`main.ts:44-50`) روی آن‌ها عملاً اجرا نمی‌شود و اسکیماهای Swagger خالی می‌مانند.
2. **غیرفعال‌بودن کامل سخت‌گیری TypeScript و نبود ESLint:** در `backend/tsconfig.json:16-20` تمامی پرچم‌های `strictNullChecks`, `noImplicitAny`, `strictBindCallApply`, `forceConsistentCasingInFileNames` خاموش (`false`) هستند و `eslint` در `devDependencies` نصب نیست.
3. **وارونگی جهت وابستگی ماژول‌ها (Inverted Dependencies) و فایل‌های غول‌آسا:**
   - چرخه وابستگی (`forwardRef`) وجود ندارد (نقطه قوت)، اما `TrainersModule` و `AdminModule` به لایه shim (`ClientModule`) وابسته‌اند و `ClientModule`/`AdminModule` مستقیماً به داخل `this.finance.store.prisma` و `.audit()` دست‌درازی می‌کنند و رویدادهای غیرمالی را در جدول `finance_audit` می‌ریزند!
   - `FinanceController` مستقیماً داخل کنترلر تراکنش دیتابیس باز می‌کند (`finance.controller.ts:178-271`).
   - ۴ فایل غول‌آسا (>۴۰۰ خط): `finance.service.ts` (**۱٬۶۶۰ خط**)، `finance.resources.ts` (**۹۵۸ خط**)، `admin-data.service.ts` (**۸۴۷ خط**)، `client.service.ts` (**۴۸۱ خط**).
4. **مدل‌های دوپاره (Split-Brain Data Models):**
   - وزن کاربر در `UsersService.recordWeight` با `bmi/bmr/tdee` درج می‌شود ولی `PersonalDataService.saveWeight` آن‌ها را `null` می‌کند.
   - تمرین/تغذیه در دو جدول موازی (`WorkoutLog`/`MealLog` با امتیاز +۲۰/+۵ در برابر `WorkoutDailyLog`/`FoodDailyLog` با امتیاز ۰) ذخیره شده و هنگام خواندن merge می‌شوند.
   - پرداخت در دو استک موازی (`PaymentsService` + `PaymentSession` بر حسب `Float` تومان در برابر `FinanceService` + `FinanceOrder` بر حسب `Int` ریال).
   - `GamificationService` و متدهای نوشتن `WalletService` و `SmsService.notify*` کاملاً کد مرده (Dead Code) هستند.
5. **باگ‌های زیرساختی Bootstrap و فیلتر خطا:**
   - `AllExceptionsFilter` (`all-exceptions.filter.ts:23-33`) فیلد `code` (مثل `INSUFFICIENT_BALANCE`) را حذف کرده و روی خطاهای 400/503 برچسب `error: 'Internal Server Error'` برمی‌گرداند.
   - حد بدنه JSON اکسپرس روی پیش‌فرض `100kb` مانده در حالی که سرویس‌ها چک‌های `160kb` تا `512kb` انجام می‌دهند (خطای 413 پیش از رسیدن به سرویس).
   - نبود `app.enableShutdownHooks()`، بلعیدن خطای بوت در `bootstrap().catch(() => ...)`، و نادیده گرفتن `UPLOAD_DEST`/`UPLOAD_MAX_SIZE` در `StorageService` (هاردکد `.local/uploads` و بافر ۲۵ مگابایتی در RAM).
6. **گلوگاه‌های بحرانی کارایی و مقیاس‌پذیری:**
   - **قفل سراسری `pg_advisory_xact_lock(725310491)` (`finance.store.ts:24`):** کل تراکنش‌های نوشتن پلتفرم را تک‌نخی کرده (حتی داخل `GET /finance/earnings/:trainer`!).
   - **طوفان‌های N+1 و اسکن RAM:** `leaderboard` (تا ۷٬۰۰۱ کوئری)، `chat/conversations` (تا ۱٬۰۰۱ کوئری)، `admin/wallets` (تا ۱٬۰۰۰ تراکنش قفل‌شده متوالی)، `CommunityDataService`/`PersonalDataService` (بارگذاری ۵٬۰۰۰ ردیف در RAM + Join $O(N \times M)$ + حذف بی‌صدای داده‌های بعد از ۵٬۰۰۰ ردیف)، `AdminDataService.broadcast` (حلقه هم‌زمان ۱۰٬۰۰۰ کاربر در یک درخواست HTTP).
   - **موانع چندنمونه‌ای (Multi-Instance):** `ChatGateway.onlineUsers` در RAM بدون Redis Adapter، ریت‌لیمیت `AiProxyService` در RAM، و فایل‌های آپلود روی دیسک محلی.

---

## ۴. ممیزی دقیق مسیرهای قابل حذف فوری و نقشه بازنشستگی لایه Shim

### الف) ۶ مسیر قدیمی بک‌اند با **۰ مصرف‌کننده در فلاتر** (حذف/قفل فوری در هفته اول)
تاییدشده توسط اسکن هر دو متخصص فلاتر و بک‌اند:
1. `POST /api/workouts/exercises/custom` *(بدون RBAC مناسب)*
2. `POST /api/nutrition/foods` *(بدون `@Roles(Role.ADMIN)` — فلاتر از `/client/foods` استفاده می‌کند)*
3. `GET /api/users/search` *(دورزننده `isPublicProfile` و `userBlock`)*
4. `/api/workouts/programs*` و `/api/nutrition/plans*` *(نشت `trainer.phone` و `passwordHash`)*
5. `POST /api/payments/request` و متدهای نوشتن `WalletService.{creditBalance,debitBalance}` *(دوگانگی زیبال بدون Audit)*
6. `POST /api/ai/chat` و `POST /api/ai/generate-plan` *(دارای باگ حذف `dto.injuries` و بلعیدن خطای `403`/`429`)*

*(مسیرهای قدیمی که هنوز در فلاتر مصرف دارند و باید حفظ و هاردنینگ شوند: `GET /users/me`, `GET /workouts/exercises` [با فیلتر `isCustom`/`is_deleted`], `GET /nutrition/foods`, `GET /workouts/logs`, `GET /nutrition/logs`, `GET /trainers` [با اصلاح `orderBy` در SQL], `GET /payments/callback/zibal`.)*

### ب) اندازه واقعی لایه Shim در فلاتر (دقیقاً ۳۶ فایل!)
برخلاف تصور اولیه که جداسازی فلاتر ممکن است ماه‌ها طول بکشد، متخصص فلاتر اندازه دقیق وابستگی به shim را احصا کرد:
- `/finance/resources/:kind`: **۱۸ فایل** (تخمین ۱ تا ۱.۵ هفته برای تبدیل به متدهای تایپ‌شده `FinanceApi`)
- `/client/data/:kind`: **۱۱ فایل** (تخمین ۱ هفته)
- `/client/community/:kind`: **۷ فایل** (تخمین ۴ تا ۵ روز)
- نام‌های legacy (`auth_user_id` در ۱۴ فایل، `title.rendered` در ۹ فایل، `starter_version` در ۲ فایل): ۲ تا ۳ روز
- انتقال AI Transport به پروکسی بک‌اند: **۲ فایل** (`openai_service.dart`, `openai_coach_turn.dart` — ۱ تا ۲ روز)؛ انتقال کامل `ai_workout_generator_service.dart` (۲٬۱۵۵ خط) به سرور: ۲ تا ۳ هفته.

---

## ۵. نقشه ۳ فازی تبدیل به «بک‌اند تمیز و کاملاً جدا از فلاتر»

```mermaid
flowchart LR
    P1["فاز ۱ (هفته ۱-۲)<br/>استقلال فیزیکی و ایمنی<br/>بدون شکستن فلاتر"] --> P2["فاز ۲ (هفته ۲-۴)<br/>حذف دوگانگی، قفل سراسری،<br/>N+1 و زیرساخت Redis/S3"] --> P3["فاز ۳ (هفته ۴-۸)<br/>API v2 کانونیکال و<br/>بازنشستگی app_api_bridge"]
```

1. **فاز ۱ — استقلال فیزیکی و ایمن‌سازی بدون شکستن فلاتر (هفته ۱–۲):**
   - حذف خواندن `../lib/...` از `backend/test/debug-accounts.test.cjs` (استفاده از فایل JSON قراردادی مشترک یا انتقال تست تطبیق به CI ریشه)؛ حذف `prisma/seed.ts` (حفظ فقط `bootstrap.ts`)؛ تخلیه ۷۴۸ مگابایت NDK از `backend/.local/`؛ بسته‌بندی `achievements.json` در `nest-cli.json`؛ ساخت `backend/Dockerfile`, `.dockerignore`, `.gitignore`.
   - فعال‌سازی `JwtAuthGuard` به‌صورت `APP_GUARD`، حذف ۶ روت بی‌مصرف، بستن بای‌پس `catalog-write.ts:55` و فیلتر `GET /workouts/exercises`، حفظ `code` در `AllExceptionsFilter`، افزودن `enableShutdownHooks()` و `express.json({ limit: '1mb' })`.
2. **فاز ۲ — حذف گلوگاه‌های مقیاس‌پذیری و پاک‌سازی ماژول‌ها (هفته ۲–۴):**
   - جایگزینی قفل سراسری `pg_advisory_xact_lock` با سلسله‌مراتب قفل سطری؛ جداسازی `AuditModule` از `FinanceModule`؛ شکستن `FinanceService` (۱٬۶۶۰ خط) به ۵ سرویس متمرکز (`Checkout`, `Escrow`, `Payout`, `Subscription`, `Entitlement`).
   - حذف N+1 روی `leaderboard` (۷٬۰۰۱ -> ۱ کوئری)، `chat/conversations` (۱٬۰۰۱ -> ≤۴ کوئری) و `admin/wallets`.
   - افزودن Redis (`@socket.io/redis-adapter`, `@nestjs/throttler`, AI quotas, BullMQ برای Broadcast/Escrow/FCM) و انتقال `StorageService` به MinIO/S3 با Presigned URL.
   - حذف کدهای مرده (`GamificationService`, `WalletService` writers, `PaymentsService` Zibal duplication).
3. **فاز ۳ — جداسازی قراردادی کامل (`/api/v2`) و حذف Shim (هفته ۴–۸):**
   - تبدیل مدل‌های پرترافیک `client_documents` (`trainer_channels`, `trainer_channel_posts`, `exercise_comments`, `comment_reactions`) به جداول رابطه‌ای با FK و Index؛ ادغام `WorkoutDailyLog`/`WorkoutLog` و `FoodDailyLog`/`MealLog`.
   - انتقال فیدهای WordPress (مقالات، اسطوره‌ها، ویدیوها، sync کاتالوگ) و موتور تولید برنامه AI به بک‌اند NestJS.
   - فعال‌سازی TypeScript `"strict": true` + ESLint + DTOهای کامل `class-validator` (`forbidNonWhitelisted: true`) روی `/api/v2/*`؛ مهاجرت ۳۶ فایل فلاتر به کلاینت‌های تایپ‌شده و حذف کامل `app_api_bridge.dart` و مسیرهای `/client/data/:kind`، `/client/community/:kind` و `/finance/resources/:kind`.
