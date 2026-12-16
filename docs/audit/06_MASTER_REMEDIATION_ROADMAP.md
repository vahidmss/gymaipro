# نقشه راه اجرایی اصلاح، مقاوم‌سازی و جداسازی (Master Remediation Playbook)

این سند چک‌لیست عملیاتی، اولویت‌بندی‌شده و بدون هم‌پوشانی بر اساس اجماع میزگرد ۳۶۰ درجه ۵ متخصص است. هر موج (Wave) معیار پذیرش مشخص و دستور راستی‌آزمایی دارد و می‌توان هر بند آن را مستقیماً به اسپرینت یا `/harden-fix` تحویل داد.

---

## موج ۰ — پاسخ فوری به حادثه و کلیدهای اضطراری (۲۴ ساعت اول — P0 Incident)

| کد | اقدام اجرایی | فایل‌ها / هدف | معیار پذیرش و راستی‌آزمایی |
|---|---|---|---|
| **W0-1** | **پاسخ حادثه `Secret.docx`:** تغییر (Rotate) تمامی رمزها، کلیدهای API، توکن‌های JWT/DB و دسترسی‌های SSH/VPS؛ انتقال به Vault؛ افزودن `Secret.docx` و `*.docx` به `.gitignore`؛ پاک‌سازی تاریخچه گیت با `git filter-repo --invert-paths --path Secret.docx` و force-push | `Secret.docx`, `.gitignore`, کل تاریخچه گیت | `git log --all -- Secret.docx` خروجی خالی برگرداند؛ تمامی کلیدهای قدیمی باطل شده باشند |
| **W0-2** | **حذف مقادیر واقعی از `.env.example` و اسکریپت‌های خطرناک:** پاک‌کردن `JWT_SECRET`, `JWT_REFRESH_SECRET` و `ZIBAL_MERCHANT_ID` نمونه؛ حذف دستورالعمل `OPENAI_API_KEY` از `scripts/build-web.ps1:29` و `run-android-debug.ps1:18` | `backend/.env.example:9-10,21`, `scripts/build-web.ps1`, `scripts/run-android-debug.ps1` | هیچ مقدار واقعی‌نما در `.env.example` یا اسکریپت‌ها وجود نداشته باشد |
| **W0-3** | **خروج ۷۴۸ مگابایت NDK از `backend/.local/`** و حذف `v36_data.json` و `Microsoft/.../ModuleAnalysisCache` | `backend/.local/`, `v36_data.json` | پوشه `backend/` بدون هیچ آرتیفکت اندروید/فلاتر باشد |

---

## موج ۱ — دروازه اجباری انتشار (P0 Hard Launch Blockers — هفته ۱ تا ۲)

> **قانون:** هیچ کاربر یا تراکنش مالی واقعی پیش از تکمیل ۱۰۰٪ موج ۱ نباید روی پروداکشن برود.

### ۱.۱ امنیت احراز هویت، استارتاپ Fail-Fast و Rate Limiting
- [ ] **W1-01 (Fail-Fast Config + حذف Fallbackهای JWT):** حذف تمام پیش‌فرض‌های هاردکد در `auth.module.ts:16`, `jwt.strategy.ts:23`, `auth.service.ts:275,305,310`؛ افزودن Zod validation در `ConfigModule.forRoot` (الزام `JWT_SECRET !== JWT_REFRESH_SECRET` با طول `>=32`، مسدودکردن `ZIBAL_MERCHANT_ID="zibal"` و `SMS_TRANSPORT=console` و `CORS_ORIGINS` خالی در `NODE_ENV=production`، الزام `https://` برای `ZIBAL_CALLBACK_URL`).
- [ ] **W1-02 (قفل‌کردن `devCode` و `debug-accounts.ts`):** محدودکردن `devCode` (`auth.service.ts:98-104`) و شبیه‌ساز پیامک (`sms.service.ts:56-65`) به `localDebugAccountsEnabled && isLocalDebugAccount`؛ افزودن شرط صریح `ENABLE_LOCAL_DEBUG_ACCOUNTS=true` در `debug-accounts.ts:15-24` + رد خودکار در صورت وجود هر متغیر پروداکشنی.
- [ ] **W1-03 (Throttling + OTP Lockout + Refresh Rotation + Logout):** نصب `@nestjs/throttler` (سراسری + محدودیت شدید `/auth/*` و `/payments/callback/zibal`)؛ ثبت شمارنده تلاش روی `OtpCode` (ابطال بعد از ۵ خطا) و باطل‌سازی OTPهای قبلی هنگام resend؛ کاهش Access TTL به `15m`؛ ذخیره هش SHA-256 توکن‌های Refresh (`jti` + `familyId`) در DB با چرخش یک‌بارمصرف و افزودن `POST /auth/logout` و `POST /auth/logout-all`.
- [ ] **W1-04 (چک واقعی پیامک Payamito):** اصلاح `sms.service.ts:68-87` برای بررسی `RetStatus === 1` و `Value` عددی > 0 و حذف کاراکتر `;` از پارامترهای الگو.
- [ ] **W1-05 (Global `APP_GUARD` + حذف ۶ روت قدیمی + بستن باگ کاتالوگ):** ثبت `JwtAuthGuard` به‌عنوان `APP_GUARD` (با `@Public()` روی `HealthController` و `StorageController.read`)؛ حذف کامل ۶ روت بدون مصرف‌کننده (`POST /workouts/exercises/custom`, `POST /nutrition/foods`, `GET /users/search`, `/workouts/programs*`, `/nutrition/plans*`, `POST /payments/request`, `/ai/chat`, `/ai/generate-plan`)؛ فیلترکردن `isCustom`/`is_deleted` در `GET /workouts/exercises` (`workouts.service.ts:26`)؛ الزام `approved === true` در `catalog-write.ts:55` و `client.service.ts:215` و حذف `is_public` از ورودی مربیان تاییدنشده در `community-data.service.ts:83`.

### ۱.۲ بستن حفره‌های بحرانی مالی (C1–C4) و DoS
- [ ] **W1-06 (رفع Double-Spend و فریز در `cancelPurchase`):** در `finance.service.ts:807-870` رد لغو در صورت `releasedAt != null`, `escrowStatus IN ('frozen','withdrawable')`, `deliveries` غیرخالی، یا `relation.startDate != null`؛ در `escrowAction("release")` (`:1084-1101`) الزام `programSentAt != null` یا ثبت اتمیک تحویل.
- [ ] **W1-07 (رفع گیر افتادن وجوه Zibal و حذف برنامه خریداری‌شده):** در `finance.service.ts:212-261` هدایت خطاهای `fulfill()` پس از تسویه زیبال به `late_payment_refund`؛ افزودن `ZibalGateway.inquiry(trackId)` برای کد `201`؛ تبدیل `client.service.ts:470-478` (`deleteProgram`) به Soft-Archive و مسدودکردن حذف برنامه‌های متصل به `TrainerPurchase`/`FinanceOrder`.
- [ ] **W1-08 (رفع باگ ۱۰ برابری ادمین و ۴۰۰ کیف‌پول‌ها):** اصلاح `lib/admin/screens/admin_wallets_screen.dart` و `admin_service.dart` (تبدیل تومان×۱۰ و تغییر فیلد به `amountRial`)؛ مجازکردن `balance`/`available_balance` در `finance.resources.ts:295`؛ اصلاح قرارداد `AdminDiscountCodesScreen`, `AdminWalletActionsScreen`, `discount_service.dart:168`, `admin_financial_screen.dart:236`.
- [ ] **W1-09 (رفع قفل ۱ میلیارد ریال مربیان و DoS Leaderboard):** برداشتن سقف `MAX_RIAL` از موجودی تجمعی `TrainerFinanceAccount.balanceRial` (`finance.service.ts:899`) و جداسازی تراکنش هر مربی در `refreshEscrow`؛ جایگزینی کوئری ۷٬۰۰۱تایی `@Public() GET /api/gamification/leaderboard` (`ranking.service.ts:93-104`) با کوئری ایندکس‌شده/کش‌شده بر پایه `Profile.points`.

### ۱.۳ هاردنینگ HTTP/WS، AI/Cloudflare و کلاینت موبایل
- [ ] **W1-10 (هاردنینگ Express، Socket.IO و PAN شتاب):** غیرفعال‌کردن Swagger در `NODE_ENV=production` (`main.ts:52-63`)، نصب `helmet()`، `app.enableShutdownHooks()`، `express.json({ limit: '1mb' })`، حفظ `code` در `AllExceptionsFilter`؛ اعمال `CORS_ORIGINS` روی `ChatGateway` (`chat.gateway.ts:19-22`) و حذف JWT از query string (`:51`)؛ رمزنگاری AES-256-GCM و ماسک `FinancePayout.cardNumber` (`finance.resources.ts:129`).
- [ ] **W1-11 (امن‌سازی کامل AI و Cloudflare Relay):** تغییر پیش‌فرض `AppConfig.openaiUseProxy = true` و حذف `OPENAI_API_KEY`/`SMS_API_*`/`ZIBAL_*` و `PatternSmsService` از فلاتر؛ بستن بای‌پس ۱۲۰ روزه `requireAiAccess` (`finance.service.ts:1563`) و حذف نقش‌های `system`/`developer` از کلاینت (`ai-proxy.ts:18`) با سقف توکن؛ قفل‌کردن `cloudflare/openai-relay` به `POST /v1/chat/completions` + `timingSafeEqual` + IP allowlist و ارسال هدر `X-Relay-Secret` از `ai-proxy.ts:62`.
- [ ] **W1-12 (ایمنی کلاینت فلاتر و APK):** انتقال توکن‌ها به `flutter_secure_storage`؛ اصلاح `BackendSession.isExpired`، بازگشت `null` در خطای JWT و انتشار یکپارچه `onAuthStateChange`؛ حذف `android:usesCleartextTraffic="true"` از release و افزودن `android:allowBackup="false"`؛ الزام HTTPS + دامنه `dl.gymaipro.ir` + چک‌سام SHA-256 امضاشده در `ApkInstallService`؛ Fail-fast نبود `API_BASE_URL` در Release + تبدیل `_envString` به `const String.fromEnvironment`؛ پاک‌سازی کلید `finance_intent_*` پس از رسید نهایی؛ افزودن `'finance_changed'` به `socket_service.dart:57-58`؛ اصلاح ۴۰۰ `friendship_requests` در `MyClubService`/`NotificationFallbackSyncService`؛ تبدیل ۵ `ChangeNotifierProvider(create:)` در `main.dart:572-591` به `.value`.

*تایید موج ۱:* `npm --prefix backend run build && npm --prefix backend test` (تست‌های جدید برای هر بند P0) + `flutter test` + تست دستی سناریوهای `cancelPurchase`, `verifyTrack(201)`, `devCode` در `NODE_ENV=staging`, و `admin_wallets_screen`.

---

## موج ۲ — مقیاس‌پذیری، مهاجرت `BIGINT` ریال، Push/FCM و زیرساخت CI/Docker (P1 — هفته ۲ تا ۴)

- [ ] **W2-01 (حذف قفل سراسری `pg_advisory_xact_lock`):** پیاده‌سازی سلسله‌مراتب قفل سطری (`users/wallets` -> `trainer_finance_accounts` -> `finance_discounts` [با جدول `discount_redemptions`] -> `finance_orders/purchases/payouts`)؛ حذف `releaseMatured` از `GET /finance/earnings/:trainer` و لیست کیف‌پول ادمین (بازنویسی با `GROUP BY`)؛ جداسازی `AuditModule` از `FinanceStore`.
- [ ] **W2-02 (مهاجرت `BIGINT` ریال و حذف `ON DELETE CASCADE`):** Expand-Backfill-Switch-Drop تمام ستون‌های مالی (`wallets`, `wallet_transactions`, `finance_*`, `trainer_*`) به `BIGINT` ریال با `CHECK ("balanceRial" >= 0)`، `balanceBeforeRial`/`balanceAfterRial`، `TrainerLedgerEntry`، `ON DELETE RESTRICT`، و افزودن FKها و ایندکس‌های بانکی (`refNumber`, `(status, expiresAt)`). یکسان‌سازی `Profile.id = User.id` و قیمت‌های مربی در `TrainerDetail`.
- [ ] **W2-03 (حذف N+1 چت و افزودن Redis + MinIO/S3):** بازنویسی `ChatService.getMyConversations` (از ۱٬۰۰۱ به ≤۴ کوئری)؛ افزودن `@socket.io/redis-adapter` + Redis presence (محدودسازی `presence_update` به هم‌صحبت‌ها و قطع سوکت هنگام ban/block) + Redis برای `@nestjs/throttler` و AI Token Ledger؛ انتقال `StorageService` از `.local/uploads` به S3/MinIO با Presigned URL + اعتبارسنجی magic-byte صوت/ویدیو + `CSP: sandbox` روی PDF + رفع باگ `contains` در ACL.
- [ ] **W2-04 (پیاده‌سازی واقعی FCM Push و BullMQ):** نصب `firebase-admin` و BullMQ در بک‌اند برای ارسال واقعی پوش نوتیفیکیشن، پاک‌سازی توکن‌های منقضی، اجرای غیرهم‌زمان `AdminDataService.broadcast` (حذف حلقه ۱۰٬۰۰۰ کاربر در HTTP) و اجرای زمان‌بندی‌شده `releaseMatured`؛ حذف ۴ مسیر مرده `/api/functions/*` در فلاتر و اصلاح `NotificationPushInvoker` (`status 2xx`).
- [ ] **W2-05 (استقلال فیزیکی بک‌اند + Docker + CI/CD):**
  - جداکردن `backend/test/debug-accounts.test.cjs` از `../lib/debug/debug_test_accounts.dart`؛ حذف `backend/prisma/seed.ts`؛ بسته‌بندی `achievements.json` در `nest-cli.json`.
  - ساخت `backend/Dockerfile` (multi-stage)، `backend/.dockerignore`، `backend/.gitignore`، `docker-compose.yml` (Postgres + Redis + MinIO) و `/api/health/live` + `/api/health/ready`.
  - ساخت `.github/workflows/ci.yml` (`gitleaks` + `backend build/test` + `flutter analyze/test`) و اصلاح اسکریپت‌های بیلد اندروید (`checkReleaseBuilds = true`, رفع تضاد `arm64-v8a`, افزودن `--obfuscate --split-debug-info`، لیست سیاه اسرار در اسکریپت بیلد) و اصلاح `scripts/fix-music-cdn-cors.sh`.

---

## موج ۳ — جداسازی قراردادی کامل (`/api/v2`)، انتقال WordPress/AI و احیای Web (P2 — هفته ۴ تا ۸)

- [ ] **W3-01 (بازنشستگی لایه Shim و `app_api_bridge.dart`):** ارتقای موجودیت‌های پرترافیک `client_documents` (`trainer_channels`, `trainer_channel_posts`, `exercise_comments`, `comment_reactions`) به جداول رابطه‌ای با صفحه‌بندی SQL (رفع برش ۵٬۰۰۰ ردیفی RAM)؛ ادغام `WorkoutDailyLog`/`WorkoutLog` و `FoodDailyLog`/`MealLog`؛ شکستن `FinanceService` (۱٬۶۶۰ خط) به ۵ سرویس bounded؛ مهاجرت ۳۶ فایل فلاتر به کلاینت‌های تایپ‌شده `/api/v2/*` و حذف `app_api_bridge.dart`.
- [ ] **W3-02 (جمع‌کردن کامل WordPress و موتور AI در بک‌اند):** انتقال فید مقالات/اسطوره‌ها/ویدیوها و ETL کاتالوگ ادمین (`exercise_sync_service.dart`) به بک‌اند NestJS و حذف ۲۷ فایل ارجاع WordPress و `wordpress_http_insecure.dart` از فلاتر؛ انتقال منطق `ai_workout_generator_service.dart` (۲٬۴۰۲ خط) و پرامپت‌سازی به بک‌اند.
- [ ] **W3-03 (آماده‌سازی Flutter Web/PWA در صورت نیاز کسب‌وکار):** جایگزینی ۳۵ ایمپورت `dart:io` با conditional imports؛ حذف `WebProxyUrl` و تنظیم CORS استاندارد روی `dl.gymaipro.ir`؛ انتقال Refresh Token وب به کوکی `HttpOnly`؛ افزودن SRI/self-host برای `cropperjs` و هدرهای CSP.
- [ ] **W3-04 (امن‌سازی دیپ‌لینک و لینک‌های خارجی):** انتقال `gymaipro://` به Android App Links / iOS Universal Links و محدودسازی `ExternalUrlLauncher` به `https://` (+ `gateway.zibal.ir` برای پرداخت).

---

## موج ۴ — بهداشت کد، TypeScript Strict، ماژولارسازی و بازنویسی مستندات (P3 — مستمر)

- [ ] **W4-01 (کیفیت کد بک‌اند):** فعال‌سازی تدریجی `strictNullChecks`, `noImplicitAny`, `strict: true` در `backend/tsconfig.json`، نصب ESLint، جایگزینی ۷۰ `@Body: any` با DTOهای `class-validator` و فعال‌سازی `forbidNonWhitelisted: true`؛ حذف کدهای مرده (`GamificationService`, `WalletService` writers, `bcrypt`).
- [ ] **W4-02 (کیفیت کد فلاتر و پاک‌سازی وابستگی‌ها):** حذف پکیج‌های بی‌استفاده (`animate_do`, `sign_in_with_apple`, `percent_indicator`, `json_annotation`, `build_runner`, `json_serializable`, `flutter_lints`, `play:core`, `okhttp`) و ادغام `http` داخل `dio`؛ حذف `payment_deeplink_guard.dart` و متدهای مرده `WalletService`؛ ماژولارسازی تدریجی ۴۶ فایل بالای ۱٬۰۰۰ خط (پیشنهاد: `/lossless-modularize`)؛ کاهش ۵۷۲ `discarded/unawaited_futures` و ۱٬۳۹۲ `avoid_catches_without_on_clauses`.
- [ ] **W4-03 (به‌روزرسانی کامل مستندات پروژه):** بازنویسی `README.md` (پیشنهاد: `/truthful-readme`)، اصلاح یا آرشیو مستندات منسوخ (`docs/PUSH_NOTIFICATIONS_SETUP.md`, `APP_COMPREHENSIVE_DOCUMENTATION.md`, `ARCHITECTURE.md`, `docs/chat_features.md`, `docs/WEB_PWA_DEPLOY.md`, `docs/TOOLCHAIN_UPGRADE.md`) و لینک‌دهی به `docs/audit/README.md`.
