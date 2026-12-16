# گزارش جامع ممیزی امنیت و تیم قرمز (Security & Red-Team Deep Audit)

> **امتیاز نهایی امنیت (پس از میزگرد):** **4.2 / 10 — HARD NO-GO FOR PRODUCTION**  
> **استانداردهای مرجع:** OWASP API Security Top 10 (2023) · OWASP Top 10 (2021) · OWASP MASVS / Mobile Top 10  
> **سیاست افشا:** تمامی مقادیر واقعی اسرار، توکن‌ها و کلیدها در این سند به‌طور کامل با `[REDACTED]` پنهان شده‌اند و صرفاً موقعیت دقیق (`file:line`) و تحلیل ریسک درج شده است.

---

## ۱. جدول جامع یافته‌های امنیتی (مرتب‌شده بر اساس اولویت)

| شناسه | عنوان آسیب‌پذیری | شدت | اولویت | OWASP | موقعیت کلیدی (`file:line`) |
|---|---|---|---|---|---|
| **SEC-00** | ثبت فایل اسرار `Secret.docx` در تاریخچه گیت (`origin/main`) | **CRITICAL** | **P0** | A02 / Supply Chain | `Secret.docx` (کامیت `b0b3c5055`)، `.gitignore` |
| **SEC-01** | fallback هاردکد `JWT_REFRESH_SECRET` بدون چک استارتاپ + مقادیر واقعی در `.env.example` | **CRITICAL** | **P0** | A02 / A07 | `backend/src/modules/auth/auth.service.ts:275,310`, `backend/.env.example:9-10,21` |
| **SEC-02** | افشای Fail-Open کد OTP (`devCode`) در تمام حالت‌های `NODE_ENV !== 'production'` + نشت VPS در `debug-accounts` | **CRITICAL** | **P0** | A07 | `backend/src/modules/auth/auth.service.ts:98-104`, `sms.service.ts:56-65`, `debug-accounts.ts:15-24` |
| **SEC-03** | نبود Rate Limiting سراسری، نبود OTP Lockout، و توکن‌های رفرش ۳۰ روزه غیرقابل ابطال (بدون `/auth/logout`) | **CRITICAL** | **P0** | A07 / A04 | `backend/src/app.module.ts`, `auth.service.ts:67-135,272-318` |
| **SEC-04** | بای‌پس سندباکس زیبال (`ZIBAL_MERCHANT_ID="zibal"`) در پروداکشن | **CRITICAL** | **P0** | A04 / A05 | `backend/src/modules/finance/zibal.gateway.ts:8-15`, `payments.service.ts:12-14` |
| **SEC-05** | DoS بدون احراز هویت روی `@Public() GET /api/gamification/leaderboard` (~۷٬۰۰۱ کوئری/درخواست) | **CRITICAL** | **P0** | API4 / A04 | `gamification.controller.ts:16-22`, `ranking.service.ts:30-40,93-104` |
| **SEC-06** | آپدیتر APK بدون HTTPS، بدون Allowlist دامنه و بدون SHA-256 همراه با `usesCleartextTraffic="true"` | **HIGH** | **P1** | A08 / MASVS-NETWORK | `android/app/src/main/AndroidManifest.xml:14,21`, `lib/services/apk_install_service.dart:40-116` |
| **SEC-07** | نبود RBAC روی `POST /nutrition/foods` و `POST /workouts/exercises/custom` + دورزدن Moderation کاتالوگ توسط مربی | **HIGH** | **P1** | API1 / API5 | `nutrition.controller.ts:48-52`, `workouts.controller.ts:25,52`, `catalog-write.ts:55`, `community-data.service.ts:83,102`, `auth.service.ts:214` |
| **SEC-08** | معماری افشای کلید سمت کلاینت (`OPENAI_API_KEY` پیش‌فرض مستقیم + `PatternSmsService` نیتیو + کلیدهای Zibal) | **HIGH** | **P1** | MASVS-STORAGE / A02 | `lib/config/app_config.dart:175-295`, `client_secret_guard.dart:6-18`, `pattern_sms_service.dart:17-69` |
| **SEC-09** | ذخیره متنی توکن‌ها در `SharedPreferences`/`localStorage` + نبود `allowBackup="false"` + نبود Web CSP/SRI | **HIGH** | **P1** | MASVS-STORAGE / A05 | `lib/core/api_client.dart:27-138`, `AndroidManifest.xml:16-21`, `web/index.html:59-60` |
| **SEC-10** | هاردنینگ ناقص HTTP/WS: Swagger باز در پروداکشن، نبود Helmet، CORS `*` سوکت، JWT در Query String، PDFهای inline | **HIGH** | **P1** | A05 / API8 | `backend/src/main.ts:52-63`, `chat.gateway.ts:19-22,51`, `storage.controller.ts:25-34` |
| **SEC-11** | ذخیره و بازگرداندن شماره کارت ۱۶ رقمی شتاب (`cardNumber`) به‌صورت Plaintext | **HIGH** | **P1** | A02 / Privacy | `schema.prisma:858`, `finance.service.ts:1179`, `finance.resources.ts:129` |
| **SEC-12** | دورزدن فریز ادمین در `cancelPurchase()` و بای‌پس ۱۲۰ روزه + نقش `system`/`developer` در `AiProxyService` | **HIGH** | **P1** | API1 / API4 | `finance.service.ts:807-870,1563-1573`, `ai-proxy.ts:18,54-56` |
| **SEC-13** | شکاف‌های باقی‌مانده مجوز/حریم خصوصی: نشت موبایل مربی، حذف برنامه توسط مربی اخراجی، باگ `contains` در Storage ACL، اتاق‌های سوکت کهنه، Points Farming | **MEDIUM** | **P2** | API1 / API3 | `workouts.service.ts:163`, `nutrition.service.ts:126`, `users.service.ts:125`, `client.service.ts:470`, `storage.service.ts:58-66`, `chat.gateway.ts:73,90` |
| **SEC-14** | سطح حمله گسترده Cloudflare Relay (`/v1/*`، CORS `*`، مقایسه `!==` غیرثابت‌زمان) + نبود Magic-Byte صوت/ویدیو | **MEDIUM** | **P2** | A01 / A05 | `cloudflare/openai-relay/src/index.ts:8-55`, `storage.service.ts:31-34` |
| **SEC-15** | هاردنینگ کلاینت موبایل: `url_launcher` بدون Allowlist، ریسک ربودن `gymaipro://`، غیرفعال بودن Android Release Lint، `isExpired => false`، TLS Bypass کامپایل‌شده | **MEDIUM** | **P2** | MASVS-PLATFORM | `external_url_launcher.dart:13-106`, `AndroidManifest.xml:46-51`, `build.gradle.kts:58-61`, `app_api_bridge.dart:243,320`, `wordpress_http_insecure.dart:20,45` |
| **SEC-16** | دورزدن `ValidationPipe` در ۷۰ اندپوینت `@Body: any`، شمارش کاربران (Enumeration) بدون Throttle و نشت نام Constraint در `P2002` | **LOW** | **P3** | API3 / A05 | `main.ts:44-50`, `auth.controller.ts:18-30`, `all-exceptions.filter.ts:37-42` |

---

## ۲. جزئیات فنی یافته‌های بحرانی (P0 & P1)

### SEC-00 — حادثه فعال افشای اسرار در تاریخچه گیت (`Secret.docx`)
- **FACT:** فایل باینری و رمزگذاری‌نشده `Secret.docx` (۱۹٬۵۸۴ بایت، ۸ صفحه، ۸۴۰ کلمه) در کامیت `b0b3c50551773e0fdbfdca9ab6409083fbdf380f` (تاریخ 2026-06-15) وارد مخزن و شاخه `origin/main` شده و در `.gitignore` وجود ندارد. اسکن طبقه‌بندی بدون استخراج مقدار ثابت کرد این فایل شامل الگوهای **رمز عبور/Passphrase، کلیدهای API/Token، آدرس دیتابیس/Supabase، JWT و IP/SSH سرور** است. *(خوشبختانه `.env*`، `android/key.properties` و `secrets/firebase-service-account.json` هرگز وارد تاریخچه گیت نشده‌اند.)*
- **INFERENCE:** هر فرد یا سیستمی که به مخزن گیت دسترسی داشته باشد (یا کلون قدیمی داشته باشد) می‌تواند به سرورها، دیتابیس‌ها و سرویس‌های ثالث نفوذ کند.
- **RECOMMENDATION (اقدام ۲۴ ساعت اول):**
  1. فرض کنید **۱۰۰٪** اسرار داخل `Secret.docx` لو رفته‌اند و همه را فوراً تغییر (Rotate) دهید (رمز SSH/VPS، دیتابیس، کلیدهای API/OpenAI/Payamak/Zibal، JWT).
  2. فایل را به یک Password Manager/Vault منتقل کرده، از مخزن حذف و `Secret.docx` و `*.docx` را به `.gitignore` اضافه کنید.
  3. تاریخچه گیت را با `git filter-repo --invert-paths --path Secret.docx` پاک‌سازی و force-push کنید (و کش گیت‌هاب/کلون‌ها را باطل کنید).

### SEC-01 — fallback هاردکد `JWT_REFRESH_SECRET` بدون چک استارتاپ
- **FACT:** در `backend/src/modules/auth/auth.service.ts:275,310`، متغیر `JWT_REFRESH_SECRET` با یک مقدار پیش‌فرض هاردکد (`[REDACTED_SECRET]`) خوانده می‌شود که دقیقاً مطابق `backend/.env.example:10` است. اگرچه `storage.service.ts:17` با `config.getOrThrow('JWT_SECRET')` از نبود `JWT_SECRET` جلوگیری می‌کند، **هیچ کجای بک‌اند `JWT_REFRESH_SECRET` را با `getOrThrow` چک نمی‌کند**. علاوه‌براین، `backend/.env.example:9-10,21` مقادیر واقعی‌نما (از جمله `ZIBAL_MERCHANT_ID`) قرار داده که کپی‌کردن آن در `.env` پروداکشن فاجعه‌بار است.
- **INFERENCE:** در صورت جا افتادن `JWT_REFRESH_SECRET` در محیط تولید یا کپی‌شدن `.env.example`، مهاجم با داشتن کد مخزن می‌تواند یک Refresh Token معتبر HS256 برای UUID هر ادمین جعل کرده و در `@Public() POST /api/auth/refresh` به Access Token معتبر تبدیل کند -> **تصرف کامل ادمین**.
- **RECOMMENDATION:** حذف کامل تمام رشته‌های پیش‌فرض JWT از `auth.module.ts:16`، `jwt.strategy.ts:23` و `auth.service.ts:275,305,310`؛ افزودن اعتبارسنجی Zod/Joi در `ConfigModule.forRoot` با شرط طول `>= 32` بایت، متفاوت بودن `JWT_SECRET` و `JWT_REFRESH_SECRET` و عدم شباهت به مقادیر نمونه؛ خالی کردن مقادیر حساس در `backend/.env.example`.

### SEC-02 — افشای Fail-Open کد OTP (`devCode`) و لبه VPS در `debug-accounts.ts`
- **FACT:**
  - `backend/src/modules/auth/auth.service.ts:98-104`: `const isDev = this.configService.get('NODE_ENV') !== 'production'` -> هر زمان `NODE_ENV` ست نشده باشد یا `staging` یا غلط املایی (`prod`) باشد، کد ۶ رقمی OTP برای **هر شماره موبایلی** (حتی ادمین‌های واقعی!) مستقیم در پاسخ JSON برگردانده می‌شود.
  - `sms.service.ts:56-65`: در حالت مشابه، OTP را در لاگ چاپ کرده و `true` برمی‌گرداند.
  - `debug-accounts.ts:15-24`: روی یک VPS پشت Nginx (`HOST=127.0.0.1`) با دیتابیس محلی (`127.0.0.1/GymAI`)، اگر صرفاً `NODE_ENV=development` و `SMS_TRANSPORT=console` نشت کند، هر ۵ شرط برقرار می‌شود.
- **INFERENCE:** یک خطای ساده در متغیر محیطی استیجینگ یا تولید باعث تصرف بی‌دردسر هر حساب کاربری در کل سیستم می‌شود.
- **RECOMMENDATION:** محدودکردن `devCode` به `localDebugAccountsEnabled && isLocalDebugAccount` (Fail-Closed)، افزودن فلگ صریح `ENABLE_LOCAL_DEBUG_ACCOUNTS=true` و ابطال خودکار اگر هر متغیر پروداکشنی (`CORS_ORIGINS`, `PAYMENTS_ENABLED`, `SMS_API_USERNAME`, `ZIBAL_CALLBACK_URL` غیرمحلی) ست شده باشد.

### SEC-03 — نبود Rate Limit، نبود OTP Lockout و توکن‌های رفرش غیرقابل ابطال
- **FACT:** `@nestjs/throttler` در `backend/package.json` وجود ندارد. `verifyOtp` (`auth.service.ts:110-135`) هیچ شمارنده تلاش ناموفق یا قفل‌کردن کد ندارد و ارسال OTP جدید (`sendOtp`) کدهای منقضی‌نشده قبلی را باطل نمی‌کند (در بازه ۶۰ تا ۱۲۰ ثانیه، ۲ کد هم‌زمان معتبرند). توکن دسترسی `7d` و رفرش `30d` کاملاً stateless بدون ذخیره در دیتابیس، بدون `typ`/`jti` و بدون اندپوینت `POST /auth/logout` هستند.
- **INFERENCE:** حمله Brute-Force روی OTP و بمباران پیامکی ممکن است؛ همچنین سرقت یک Refresh Token (از `localStorage` وب یا بکاپ اندروید) دسترسی ماندگار و غیرقابل ابطال حتی پس از خروج کاربر ایجاد می‌کند (شامل امکان برداشت از کیف‌پول و ثبت درخواست تسویه مربی به کارت مهاجم).
- **RECOMMENDATION:**
  1. نصب `@nestjs/throttler` با Redis Store (سراسری + سقف سخت روی `/auth/*` و `/payments/callback/zibal`).
  2. ثبت `attempts` روی `OtpCode` (ابطال بعد از ۵ خطا + lockout موقت) و باطل‌سازی کدهای قبلی همان شماره هنگام صدور OTP جدید.
  3. کاهش Access TTL به `15m`، ذخیره هش SHA-256 توکن‌های Refresh همراه با `jti` و `familyId` در DB، چرخش یک‌بارمصرف با تشخیص Reuse، الزام `typ` مجزا، پیاده‌سازی `/auth/logout` و `/auth/logout-all` و تایید OTP ثانویه (Step-up) برای `createPayout`/`transferEarnings`.

### SEC-06 — آپدیتر APK ناامن + `usesCleartextTraffic="true"`
- **FACT:** `AndroidManifest.xml:14,21` مجوز حساس `REQUEST_INSTALL_PACKAGES` و `android:usesCleartextTraffic="true"` را سراسری فعال کرده و `android:allowBackup="false"` را جا انداخته است. `lib/services/apk_install_service.dart:40-116` فایل APK را از `config.updateUrl` بدون چک `https://`، بدون لیست سفید دامنه و بدون بررسی هش SHA-256 دانلود و نصب می‌کند.
- **INFERENCE:** در صورت حمله MITM روی HTTP یا تصرف ادمین/هاست دانلود، مهاجم می‌تواند از طریق پنجره آپدیت اجباری، بدافزار اندروید را روی گوشی همه کاربران نصب کند.
- **RECOMMENDATION:** حذف `usesCleartextTraffic="true"` از بیلد پروداکشن (انتقال ترافیک محلی به `network_security_config.xml` صرفاً در debug)، افزودن `android:allowBackup="false"`، و در `ApkInstallService` الزام `https://` + دامنه ثابت (`dl.gymaipro.ir`) + تایید SHA-256 امضاشده با کلید عمومی Ed25519 داخل اپ (یا حذف کامل `REQUEST_INSTALL_PACKAGES` در صورت توزیع از استورها).

### SEC-07 — دورزدن Moderation کاتالوگ و اندپوینت‌های بدون RBAC
- **FACT:**
  - `POST /api/nutrition/foods` (`nutrition.controller.ts:48-52`) و `POST /api/workouts/exercises/custom` (`workouts.controller.ts:52-59`) فاقد `@Roles(Role.ADMIN)` هستند و `@Public() GET /api/workouts/exercises` حرکات خصوصی (`isCustom: true`) و حذف‌شده (`is_deleted`) را فیلتر نمی‌کند.
  - **دورزدن Moderation تاییدشده توسط هر دو متخصص:** `community-data.service.ts:102` جلوی `approved: true` را برای غیرادمین می‌گیرد ولی خط `83` کل `...body` (از جمله `is_public: true`) را کپی می‌کند؛ در طرف مقابل `catalog-write.ts:55` و `client.service.ts:215` فقط `is_public === true` را چک کرده و **`approved === true` را نادیده می‌گیرند**. با توجه به امکان ثبت‌نام خودکار با نقش `TRAINER` (`auth.service.ts:214`)، هر فردی می‌تواند کاتالوگ عمومی کل اپ را آلوده کند.
- **RECOMMENDATION:** حذف روت‌های بی‌مصرف `POST /nutrition/foods` و `POST /workouts/exercises/custom`، فیلترکردن `GET /workouts/exercises`، الزام `approved === true` در `catalog-write.ts:55` و `client.service.ts:215`، و محدود کردن انتشار عمومی به مربیان تاییدشده (`trainerDetail.isVerified === true`) یا ادمین.

### SEC-08، SEC-09، SEC-10 و SEC-11 — هاردنینگ کلاینت، وب، HTTP/WS و شماره کارت
- **Client Secrets:** پیش‌فرض `AppConfig.openaiUseProxy = false` و نبود محدودیت `ClientSecretGuard` روی موبایل نیتیو باعث امکان تزریق `OPENAI_API_KEY` و یوزر/پسورد Payamak در APK/Web می‌شود -> همه حذف شوند و فقط بک‌اند مجاز به تماس با OpenAI/Payamak/Zibal باشد.
- **Token Storage & Web CSP:** مهاجرت توکن‌های موبایل از `SharedPreferences` به `flutter_secure_storage`؛ در وب استفاده از کوکی `HttpOnly; Secure; SameSite=Strict` برای Refresh Token + self-host کردن `cropperjs` (یا افزودن SRI `integrity` در `web/index.html:59-60`) + هدرهای CSP و `frame-ancestors 'none'`.
- **HTTP/WS Hardening:** بستن Swagger در `NODE_ENV=production` (`main.ts:52-63` + بلاک `/api/docs` در Nginx)، نصب `helmet()`، اعمال `CORS_ORIGINS` روی `ChatGateway` (`chat.gateway.ts:19-22`)، حذف JWT از `handshake.query?.token` (`:51`)، افزودن `Content-Security-Policy: sandbox` و `Content-Disposition: attachment` روی PDFها در `StorageController`.
- **Shetab PANs:** رمزنگاری `FinancePayout.cardNumber` در دیتابیس (AES-256-GCM) و برگرداندن نسخه ماسک‌شده (`6037-****-****-1234`) در لیست‌ها.

---

## ۳. خلاصه یافته‌های متوسط و پایین (P2 & P3)

1. **نشت شماره موبایل و `passwordHash` مربی (`workouts.service.ts:163`, `nutrition.service.ts:126`):** `include: { profile: true }` روی `trainer` کل ردیف `User` را برمی‌گرداند -> جایگزینی با `identitySelect` (و حذف روت‌های قدیمی بی‌مصرف).
2. **باگ `contains` در Storage ACL (`storage.service.ts:58-66`):** تطبیق زیررشته مسیر خصوصی باعث می‌شود اگر `logicalPath` یک فایل پیشوند فایل اشتراکی باشد، دسترسی غیرمجاز بگیرد -> تطبیق دقیق URL نرمال‌شده.
3. **اتاق‌های سوکت کهنه و نشت آنلاین بودن (`chat.gateway.ts:73,90`):** پخش سراسری `presence_update` به همه کاربران و خارج‌نکردن سوکت کاربر بن/بلاک‌شده از اتاق چت -> محدودسازی حضور به هم‌صحبت‌ها و قطع سوکت هنگام ban/block.
4. **Cloudflare Worker (`cloudflare/openai-relay/src/index.ts`):** حذف CORS `*`، محدودسازی به `POST /v1/chat/completions`، مقایسه `crypto.subtle.timingSafeEqual` و Allowlist آی‌پی سرور ایران.
5. **موبایل و دیپ‌لینک:** محدودکردن `ExternalUrlLauncher` به `https://` (و `gateway.zibal.ir` برای پرداخت)، مهاجرت به Android App Links / iOS Universal Links، فعال‌سازی مجدد `checkReleaseBuilds = true` در `build.gradle.kts:58-61`، اصلاح `BackendSession.isExpired` برای بررسی واقعی `exp` و بازگرداندن `null` در خطای parse توکن به‌جای `'default_user'`.
6. **تایید کنترل‌های امن موجود (بدون نیاز به بازنویسی):** RBAC داخلی `/finance/resources/:kind`، اعتبارسنجی سرورمحور پرداخت در `PaymentDeeplinkService`، پالایش اسرار در `CrashReportService`، چک magic-byte تصاویر/PDF و محافظت Path Traversal در `StorageService`.
