# گزارش اجرای اصلاحات و مقاوم‌سازی (Hardening Execution Log — Before vs After)

> **تاریخ اجرا:** 2026-12-16  
> **دامنه اجرا:** **موج ۱** (P0های امنیتی، مالی، DoS، AI/Cloudflare، موبایل/فلاتر، Docker/CI) + **موج ۲** (پوش نوتیفیکیشن واقعی FCM HTTP v1، اندپوینت‌های مجاز `/api/functions/*`، مایگریشن سخت‌سازی مالی دیتابیس `GymAI`، دفترکل مربی `TrainerLedgerEntry`، پروکسی کش‌شده `ContentModule` برای جداسازی آکادمی فلاتر از وردپرس، رفع باگ استارتاپ/۴۰۱/وب و حذف کدهای مرده).  
> **حفاظت دیتابیس:** تمامی عملیات بررسی و مایگریشن صرفاً و به‌طور ایزوله روی دیتابیس `GymAI` (`127.0.0.1:5432/GymAI`) اجرا و تایید شد (**۱۱ کاربر، ۳۱۸ حرکت، ۱۵۱ غذا، ۱۱ کیف‌پول، ۷/۷ مایگریشن اعمال‌شده**). هیچ‌گونه تماس، کوئری یا تغییری روی دیتابیس `nionta` انجام نشد.

---

## ۱. جدول مقایسه معیارها (Before vs After — Verified)

| شاخص (Metric) | پیش از اصلاحات (Baseline) | پس از موج ۱ و موج ۲ (Verified) |
|---|---|---|
| **Backend Build (`nest build`)** | PASS (0 errors) | **PASS (0 errors)** |
| **Backend Typecheck (`tsc --noEmit`)** | PASS (0 errors) | **PASS (0 errors)** |
| **Backend Unit & Contract Tests (`npm test`)** | 22 / 22 PASS | **33 / 33 PASS** (+11 تست جدید امنیت، مالی، FCM/Functions، Content و Ledger) |
| **Flutter Unit Tests (`flutter test`)** | 571 / 571 PASS | **572 / 572 PASS** (+تست‌های هاردنینگ، ۰ fail، ۵۹ ثانیه) |
| **Flutter Modified-Files Analyze** | 0 errors / 0 new warnings | **0 errors / 0 new warnings** (و حذف ۳ warning قدیمی در `app_initializer.dart`) |
| **مایگریشن‌های دیتابیس `GymAI`** | ۶ مایگریشن (`CASCADE`, `INT4` مربی، بدون `CHECK`/`Ledger`) | **۷/۷ مایگریشن اعمال‌شده** (`ON DELETE RESTRICT`, `CHECK >= 0`, `BIGINT` مربی و تراکنش، `trainer_ledger_entries`, ایندکس‌های تطبیق) |
| **حداکثر کوئری `/api/gamification/leaderboard`** | ~۷٬۰۰۱ کوئری SQL به ازای هر درخواست | **۱ کوئری ایندکس‌شده + کش ۳۰ ثانیه‌ای + Rate Limit** |
| **حداکثر کوئری `/api/chat/conversations`** | ~۱٬۰۰۱ کوئری N+1 | **≤ ۴ کوئری دسته‌ای (Batch)** |
| **امنیت Auth/JWT/OTP** | Fallback هاردکد، `devCode` fail-open، بدون RateLimit/Lockout/Logout | **Fail-fast Env Validator، بدون Fallback، `devCode` fail-closed، RateLimitGuard، قفل ۵ تلاشی OTP، چرخش/ابطال Refresh + `/auth/logout`** |
| **امنیت مالی (C1–C4، H1، H4)** | Double-spend، گیر افتادن وجوه Zibal، باگ ۱۰× ادمین، قفل ۱B ریال، بای‌پس ۱۲۰ روزه AI | **همه حفره‌های P0/P1 بسته شدند + دفترکل دوطرفه مربی (`TrainerLedgerEntry`) و اسنپ‌شات قبل/بعد کیف‌پول در DB** |
| **پوش نوتیفیکیشن و `/api/functions/*`** | ۴ مسیر ۴۰۴ قطعی + گزارش دروغین موفقیت | **سرویس بومی Zero-Dep `FcmPushService` (HTTP v1 RS256) + ۴ اندپوینت احراز هویت‌شده با چک عضویت/رابطه در سرور** |
| **جداسازی بک‌اند و آکادمی از وردپرس** | تست بک‌اند وابسته به `../lib/`، بدون Docker/CI، اسکرپینگ HTML وردپرس در فلاتر | **بک‌اند کاملاً مستقل (`Dockerfile`, `docker-compose`, CI) + ماژول کش‌شده `ContentModule` (`/api/content/*`) و حذف ~۴۶۵ خط اسکرپینگ وردپرس از فلاتر** |

---

## ۲. فهرست دقیق اصلاحات انجام‌شده

### الف) موج ۱ — امنیت احراز هویت، استارتاپ، Rate Limit و هدرهای HTTP
1. **اعتبارسنجی Fail-Fast محیط در بوت (`backend/src/common/config/env.validation.ts`, `app.module.ts`):** رد خودکار نبود/تشابه/ضعف `JWT_SECRET` و `JWT_REFRESH_SECRET`، رد مقادیر `.env.example`، رد `ZIBAL_MERCHANT_ID="zibal"` و `ZIBAL_CALLBACK_URL` غیر-HTTPS و `SMS_TRANSPORT=console` و `CORS_ORIGINS` خالی در `NODE_ENV=production`.
2. **حذف کامل Fallbackهای هاردکد JWT و الزام `typ` (`auth.module.ts`, `jwt.strategy.ts`, `auth.service.ts`):** استفاده از `getOrThrow('JWT_SECRET')` و `getRefreshSecret()`، کوتاه‌کردن پیش‌فرض Access TTL به `15m`، رد توکن غیر-`access` در `JwtStrategy` و رد توکن غیر-`refresh` در `refreshToken`.
3. **قفل‌کردن `devCode` و `debug-accounts.ts` (`auth.service.ts`, `debug-accounts.ts`):** محدودسازی fail-closed `devCode` صرفاً به `localDebugAccountsEnabled` و مسدودسازی `debug-accounts` در صورت وجود نشانگر تولیدی.
4. **Rate Limiting سراسری + قفل ۵ تلاشی OTP + چرخش/ابطال Refresh Token + Logout (`rate-limit.guard.ts`, `auth.controller.ts`, `auth.service.ts`):** ثبت `RateLimitGuard` و `JwtAuthGuard` به‌صورت سراسری `APP_GUARD`، باطل‌سازی OTPهای قبلی هنگام resend، قفل ۵ دقیقه‌ای پس از ۵ خطا، ذخیره هش `jti` و `familyId` در DB با تشخیص Reuse، افزودن `POST /api/auth/logout` و `POST /api/auth/logout-all`، حذف `passwordHash` از پاسخ و یکسان‌سازی `Profile.id === User.id`.
5. **هاردنینگ `main.ts`، `AllExceptionsFilter` و `HealthController`:** حذف `X-Powered-By`، هدرهای امنیتی (HSTS، `X-Frame-Options: DENY`, `nosniff`, `Referrer-Policy`, `Permissions-Policy`, `COOP`)، غیرفعال‌کردن Swagger در `production`، `express.json({ limit: '1mb' })`، `app.enableShutdownHooks()`، حفظ `code` در `AllExceptionsFilter` و افزودن `/api/health/live` و `/api/health/ready`.

### ب) موج ۱ — یکپارچگی مالی (C1–C4، H1، H4)، RBAC کاتالوگ، AI/Cloudflare، Realtime و Storage
6. **بستن Double-Spend، گیر افتادن وجوه Zibal و باگ ۱۰× ادمین (`finance.service.ts`, `zibal.gateway.ts`, `finance.resources.ts`, `client.service.ts`, `admin_wallets_screen.dart`, `admin_service.dart`, `admin_discount_codes_screen.dart`, `admin_financial_screen.dart`, `discount_service.dart`):**
   - قفل‌کردن `cancelPurchase` در وضعیت‌های آزادشده/فریز/تحویل جزئی و ثبت اتمیک در `escrowAction`.
   - افزودن `ZibalGateway.inquiry(trackId)` برای کد `201` و بازگشت خودکار `late_payment_refund` به کیف‌پول هنگام خطای `fulfill()`.
   - مسدودکردن `deleteProgram` برای برنامه‌های خریداری‌شده/در انتظار، حذف سقف مصنوعی ۱ میلیارد ریال در `releaseMatured()`، جداسازی تراکنش هر مربی در `refreshEscrow`، اصلاح تبدیل ۱۰× تومان/ریال ادمین و ماسک‌کردن شماره کارت ۱۶ رقمی شتاب (`6037-****-****-1234`).
   - منسوخ‌سازی `POST /payments/request` (`410 Gone`)، مسدودکردن سندباکس Zibal در prod و اعمال `isFrozen: false` در `WalletService.debitBalance`.
7. **بستن بای‌پس Moderation کاتالوگ، نشت PII و رفع DoS/N+1 (`catalog-write.ts`, `community-data.service.ts`, `workouts.*`, `nutrition.*`, `users.service.ts`, `ranking.service.ts`, `gamification.controller.ts`, `chat.service.ts`):** الزام `approved === true`، `@Roles(Role.ADMIN)` روی نوشتن کاتالوگ، `identitySelect` روی روت‌های عمومی، کاهش `/gamification/leaderboard` از ۷٬۰۰۱ کوئری به ۱ کوئری + کش ۳۰ ثانیه‌ای و کاهش `/chat/conversations` به ≤۴ کوئری دسته‌ای.
8. **سخت‌سازی Cloudflare Worker، AI، SMS، Socket.IO و Storage (`cloudflare/openai-relay/src/index.ts`, `ai-proxy.ts`, `ai.service.ts`, `sms.service.ts`, `chat.gateway.ts`, `storage.service.ts`, `storage.controller.ts`):** مقایسه constant-time برای `X-Relay-Secret` بدون CORS `*`، لیست سفید مدل/IP و timeout ۸۵ ثانیه‌ای، بستن بای‌پس ۱۲۰ روزه `requireAiAccess`، حفظ `dto.injuries` در پرامپت تمرین، اعتبارسنجی `RetStatus === 1` پیامک، حذف JWT از query سوکت و چک انقضای توکن، و چک magic-byte فایل‌های صوتی/ویدیویی + `CSP: sandbox` روی PDF.
9. **هاردنینگ اندروید، فلاتر و زیرساخت DevOps (`main.dart`, `socket_service.dart`, `client_secret_guard.dart`, `apk_install_service.dart`, `external_url_launcher.dart`, `AndroidManifest.xml`, `debug/AndroidManifest.xml`, `build.gradle.kts`, `backend/Dockerfile`, `backend/docker-compose.yml`, `.github/workflows/ci.yml`, `scripts/*`):** رفع ۵ باگ dispose در `main.dart`، ثبت `finance_changed`، قفل APK روی HTTPS و دامنه‌های مجاز، انتقال `usesCleartextTraffic` به debug، `allowBackup="false"`، و مستقل‌سازی کامل تست و داکرایز بک‌اند.

### ج) موج ۲ — پوش نوتیفیکیشن واقعی، مایگریشن دیتابیس `GymAI`، بهینه‌سازی بک‌اند و پاک‌سازی/جداسازی فلاتر
10. **پیاده‌سازی واقعی FCM HTTP v1 و اندپوینت‌های `/api/functions/*` (`backend/src/modules/notifications/fcm-push.service.ts`, `functions.controller.ts`, `notifications.module.ts`, `notifications.service.ts`):**
    - ارسال واقعی FCM HTTP v1 با RS256 OAuth2 بدون وابستگی خارجی اضافی (با بارگذاری از `FIREBASE_SERVICE_ACCOUNT_JSON`/`PATH`/`secrets/firebase-service-account.json` و پاک‌سازی خودکار توکن‌های `UNREGISTERED` و تنزل ایمن در محیط آفلاین/تست).
    - راه‌اندازی ۴ اندپوینت قبلاً ۴۰۴ (`send-notifications`, `send-chat-notification`, `send-program-sms`, `alert-client-crash`) با بررسی سخت‌گیرانه مجوز در سرور (عضویت مکالمه، رابطه `ACCEPTED` مربی/شاگرد یا خرید تکمیل‌شده، و سقف ۱۶ کیلوبایت برای گزارش کرش) + `@RateLimit`.
11. **مایگریشن سخت‌سازی مالی و دفترکل مربی روی دیتابیس `GymAI` (`backend/prisma/schema.prisma`, `backend/prisma/migrations/202612160001_finance_hardening/migration.sql`, `finance.store.ts`, `finance.service.ts`, `finance.resources.ts`):**
    - تغییر کلیدهای خارجی `wallets`، `wallet_transactions` و `payment_sessions` از `ON DELETE CASCADE` به `ON DELETE RESTRICT`.
    - افزودن `CHECK ("balance" >= 0)` روی `wallets` و `CHECK` غیرمنفی روی تعرفه‌های `trainer_details`.
    - ارتقای `trainer_finance_accounts.{balanceRial, reservedRial}` به `BIGINT` و ایجاد جدول دفترکل تغییرناپذیر `trainer_ledger_entries` (ثبت خودکار در آزادسازی escrow، تسویه برداشت، انتقال به کیف‌پول و بازگشت ادمین).
    - افزودن و پرکردن ستون‌های `balanceBeforeRial` و `balanceAfterRial` (`BIGINT`) روی `wallet_transactions` و نمایش آن‌ها در `finance.resources.ts` + افزودن ایندکس‌های تطبیق روی `finance_orders` و یکتایی `payment_sessions.trackId`.
12. **پاک‌سازی بدهی بک‌اند، قفل‌های محدود و ماژول پروکسی محتوا (`referrals.ts`, `catalog-write.ts`, `trainers.dto.ts`, `trainers.service.ts`, `users.dto.ts`, `backend/src/modules/content/*`, حذف `backend/prisma/seed.ts`):**
    - استفاده از `scopeKey` اختصاصی (`"referrals"`, `"catalog"`) در `FinanceStore.transaction()` تا نوشتن‌های غیرمالی پشت قفل مالی صف نکشند.
    - انتقال مرتب‌سازی مربیان (`price_low`, `price_high`, `experience`, default) به سطح SQL Prisma پیش از `skip`/`take` برای صحت صفحه‌بندی و افزودن محدوده‌های `@Min`/`@Max`/`@IsDateString` در DTOهای `trainers` و `users`.
    - ایجاد `ContentModule` (`GET /api/content/articles`, `/articles/:id`, `/fitness-legends`, `/fitness-legends/:id`, `/motivational-videos`) با کش TTL ده دقیقه‌ای و محدودیت نرخ روی سرور + حذف فایل مرده و خطرناک `backend/prisma/seed.ts`.
13. **پاک‌سازی فلاتر، ترتیب استارتاپ، وب و جداسازی آکادمی از وردپرس (`app_initializer.dart`, `api_client.dart`, `app_api_bridge.dart`, `app_config.dart`, `web_proxy_url.dart`, `gymaipro_io_http_overrides.dart`, `admin_chat_management_screen.dart`, `wallet_service.dart`, حذف `payment_deeplink_guard.dart`, `openai_service.dart`, `openai_coach_turn.dart`, `ai_engine_config.dart`, `push_notification_policy.dart`, `article_service.dart`, `fitness_legend_service.dart`, `motivational_video_service.dart`):**
    - اجرای `_loadEnvironmentVariables()` پیش از `ApiClient.instance.init()` + لود قطعی توکن (`ensureTokenLoaded()`) + شرطی‌سازی `_initializeFirebase()` بر `AppConfig.firebasePushEnabled` و حذف import مرده `dart:io` از `app_initializer.dart` و `gymaipro_io_http_overrides.dart`.
    - انتشار خودکار `BackendAuthEvent.signedOut` هنگام شکست رفرش ۴۰۱ (`onSessionInvalidated`) برای جلوگیری از وضعیت زامبی احراز هویت.
    - اصلاح `WebProxyUrl` (حذف مسیر مرده `/functions/v1/music-proxy?apikey=...`)، رفع نشت `TextEditingController` در پنل چت ادمین، حذف `payment_deeplink_guard.dart` و متدهای بلااستفاده `wallet_service.dart` و حذف شرط‌های مرده `&& true` / `&& !true` / `_envString`.
    - اتصال مستقیم `ArticleService`، `FitnessLegendService` و `MotivationalVideoService` به `GET /api/content/*` بک‌اند NestJS و حذف ~۴۶۵ خط کد اسکرپینگ HTML وردپرس از کلاینت.

---

## ۳. موارد باقی‌مانده برای تصمیم/فاز بعدی (Category C / Multi-Week Architecture)

این موارد نیازمند تصمیم عملیاتی/تایید شما یا اسپرینت‌های بعدی (موج ۳–۴) هستند:
1. **اسرار و تاریخچه `Secret.docx`:** به درخواست شما فعلاً دست زده نشد (در `.gitignore` اضافه شد) — پیش از انتشار عمومی، چرخش کلیدها و پاک‌سازی تاریخچه گیت (`git filter-repo`) انجام شود.
2. **زیرساخت مقیاس چندنمونه‌ای پروداکشن:** اتصال Redis (`@socket.io/redis-adapter` و rate-limit توزیع‌شده)، انتقال آپلودهای `.local/uploads` به MinIO/S3، و مهاجرت ذخیره توکن فلاتر به `flutter_secure_storage` (پس از `flutter pub get`).
3. **بازنشستگی فاز ۳ (`app_api_bridge.dart` و مابقی وابستگی‌های وردپرس/وب):** ۳ سرویس اصلی آکادمی اکنون به بک‌اند منتقل شدند؛ مابقی فایل‌های قدیمی shim (۳۶ فایل) و `dart:io` (۳۳ فایل باقی‌مانده) طبق نقشه ۳ فازی [`03_BACKEND_CLEANLINESS_AND_FLUTTER_DECOUPLING.md`](./03_BACKEND_CLEANLINESS_AND_FLUTTER_DECOUPLING.md) قابل بازنشستگی تدریجی هستند.
4. **نظافت‌های اختیاری دیسک و پکیج‌ها:** پوشه ۷۴۸ مگابایتی NDK در `backend/.local/` (در `.dockerignore`/`.gitignore` ایزوله شده) و وابستگی‌های بلااستفاده `bcrypt`/`@types/bcrypt` (در `backend/package.json` هنگام اجرای آنلاین `npm uninstall` با sync فایل lock) قابل حذف‌اند؛ همچنین هم‌راستاکردن پورت محلی `.env` ریشه (`3000`) با `backend/.env` (`3001`) بررسی شود.
