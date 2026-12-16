# ممیزی کیفیت فلاتر، وب/PWA، DevOps و مستندات (Flutter, Release & Docs Audit)

> **امتیاز کیفیت کد فلاتر:** **5.5 / 10** *(موبایل: مشروط به بستن P0 · وب/PWA: **NO-GO**)*  
> **امتیاز بلوغ DevOps و انتشار:** **3.5 / 10 — NO-GO**

---

## ۱. تصویر آماری کدبیس فلاتر (`lib/` و `test/`)

- **اندازه کل:** ۱٬۱۶۹ فایل Dart (**۲۹۴٬۱۶۸ خط کد**) + ۱۰۱ فایل تست (`test/`).
- **نتیجه تست واحد (`flutter test --no-pub`):** **۵۷۱ از ۵۷۱ پاس (۱۰۰٪ سبز)** در ۳ دقیقه و ۳۲ ثانیه.
- **نتیجه آنالیز ایستا (`flutter analyze --no-pub`):** **۰ error**، **۰ warning**، اما **۵٬۴۶۰ مورد `info`** (از جمله موارد خطرزا در runtime):
  - `unnecessary_type_name_in_constructor`: ۱٬۹۰۹ مورد (سبک کدنویسی Dart 3)
  - `avoid_catches_without_on_clauses`: **۱٬۳۹۲ مورد** (گرفتن بی‌قیدوشرط همه خطاها؛ ۶۹ فایل دارای `catch (...) {}` کاملاً خالی شامل `app_api_bridge.dart`, `app_initializer.dart`, `finance_api.dart`, `payment_deeplink_service.dart`)
  - `discarded_futures` (۴۸۷) + `unawaited_futures` (۸۵) = **۵۷۲ Future رهاشده بدون await/error handling**
  - `avoid_dynamic_calls`: ۶۴ مورد · `avoid_slow_async_io`: ۵۵ مورد · `print`/`debugPrint`: ۱٬۷۸۴ مورد در ۱۹۰ فایل.
- **بدهی فایل‌های غول‌آسا (God Files):** **۲۱۵ فایل > ۴۰۰ خط** و **۴۶ فایل > ۱٬۰۰۰ خط**. ۱۰ فایل بزرگ‌تر:
  1. `lib/trainer_ranking/screens/trainer_detail_screen.dart` (۲٬۸۹۹ خط)
  2. `lib/my_club/screens/confidential_user_info_screen.dart` (۲٬۷۹۴ خط)
  3. `lib/ai/services/ai_workout_generator_service.dart` (۲٬۴۰۲ خط)
  4. `lib/screens/exercise_detail_screen.dart` (۲٬۳۷۳ خط)
  5. `lib/trainer_dashboard/screens/custom_exercise_editor_screen.dart` (۲٬۲۶۷ خط)
  6. `lib/workout_log/viewmodels/workout_log_viewmodel.dart` (۲٬۲۳۲ خط)
  7. `lib/chat/screens/chat_screen.dart` (۲٬۰۷۰ خط)
  8. `lib/my_club/my_programs_screen.dart` (۱٬۹۲۲ خط)
  9. `lib/auth/screens/profile_completion_screen.dart` (۱٬۸۳۱ خط)
  10. `lib/meal_plan_builder/screens/user_details_screen.dart` (۱٬۶۹۷ خط)

---

## ۲. باگ‌های معماری، چرخه حیات و قراردادهای شکسته در فلاتر

### الف) ۵ باگ Dispose و Double-Dispose سینگلتون‌ها در `lib/main.dart:560-595` (HIGH)
- **FACT:** `_chatUnreadNotifier` هم در `_MyAppState.dispose()` (`:563`) dispose می‌شود و هم به `ChangeNotifierProvider(create: (_) => _chatUnreadNotifier)` (`:572-574`) داده شده -> **Double-Dispose**. علاوه بر آن، ۴ سینگلتون سراسری (`ScoreService()`, `AchievementService.instance`, `MusicPlayerService()`, `VideoDownloadManager()`) با `create:` ثبت شده‌اند نه `.value`.
- **INFERENCE:** هر بازسازی ریشه `MyApp` یا تست ویجت کل سینگلتون‌های اپ را dispose کرده و خطای `ChangeNotifier was used after being disposed` ایجاد می‌کند.
- **RECOMMENDATION:** تبدیل هر ۵ مورد در `lib/main.dart:572-591` به `ChangeNotifierProvider.value(value: ...)`.

### ب) باگ‌های Auth/Session و Config Loading در استارتاپ (HIGH)
1. **بارگذاری معکوس env و کد مرده `.env` (`app_initializer.dart:118-119,153-173`):** `ApiClient.instance.init()` قبل از `_loadEnvironmentVariables()` صدا زده می‌شود و چون `AppConfig.apiBaseUrl` (`app_config.dart:39-48`) حتی در **Release** به `http://10.0.2.2:3001/api` یا `http://127.0.0.1:3001/api` برمی‌گردد، `dotenv.load()` و `_BootFailureReason.missingConfig` (`main.dart:133-140`) کاملاً **کد مرده** هستند! اگر در بیلد پروداکشن `API_BASE_URL` فراموش شود، اپ بی‌صدا به `10.0.2.2:3001` وصل می‌شود.
2. **باگ `String.fromEnvironment` غیرثابت در AOT (`app_config.dart:14-18`):** تابع `_envString(String key)` از متغیر runtime به‌جای literal `const` استفاده می‌کند؛ در بیلد Release همیشه `""` برمی‌گرداند (`supportPhone`, `supportWhatsApp`, `supportTelegram`).
3. **چرخه‌حیات ناقص `BackendAuth`:**
   - `BackendSession.isExpired` (`app_api_bridge.dart:320`) همیشه `false` است و `currentSession` (`:251-257`) مقدار `refreshToken` را `null` می‌گذارد -> رفرش پیشگیرانه `AuthStateService.restoreSession()` هرگز کار نمی‌کند.
   - خطای پارس JWT در `app_api_bridge.dart:243-248` به‌جای `null` یک کاربر جعلی `BackendUser(id: 'default_user')` می‌سازد.
   - `ApiClient.init()` توکن را با `.then(...)` بدون `await` می‌خواند (۲ بار هم در `AppInitializer` صدا زده می‌شود) و `AuthStateService` مجبور به polling ۳۰۰ms شده است.
   - `OTPService.verifyOTP`, `AuthService.signUpWithPhone`, `DebugAccountLoginService.signIn` و خروج اجباری ۴۰۱ در `ApiClient` هیچ‌کدام `onAuthStateChange` منتشر نمی‌کنند -> `NotificationProvider` و لیسنرهای realtime به‌روزرسانی نمی‌شوند.

### ج) انحراف قراردادی قطعی بین فلاتر و بک‌اند (Confirmed Contract Drift)
1. **افتادن بی‌صدای `finance_changed` در `SocketService`:** بک‌اند (`finance.store.ts:47`) و `app_api_bridge.dart:647` از رویداد `finance_changed` استفاده می‌کنند، اما آرایه لیسنرهای `lib/core/socket_service.dart:57-58` آن را ثبت نکرده -> آپدیت‌های آنی کیف‌پول/اسکرو/ادمین در کلاینت نادیده گرفته می‌شوند.
2. **خطای قطعی ۴۰۰ روی `friendship_requests`:** `MyClubService` (`my_club_service.dart:55-59`) و `NotificationFallbackSyncService` (`:224-228`) بدون پارامتر اجباری `?direction=received|sent` به `/api/social/requests` وصل می‌شوند (`social.service.ts:45-46` همیشه `400` می‌دهد).
3. **۵ مسیر مرده `/api/functions/*` (همیشه ۴۰۴):** `send-program-sms`, `send-notifications`, `send-chat-notification`, `alert-client-crash`, `v1/music-proxy`.
4. **اشتراک‌های Realtime بی‌اثر:** `PrivateMessageNotificationService` به `message_updated` به‌جای `new_message` گوش می‌دهد و نمایش اعلان محلی را با تصور وجود Edge Function لغو می‌کند؛ `DashboardCacheService` به رویدادهای `<tableName>:all` گوش می‌دهد که بک‌اند هرگز منتشر نمی‌کند.
5. **ردپای باقی‌مانده Find-and-Replace:** `isFcmPushEnabled && true` / `&& !true` (`push_notification_policy.dart:17,33`)، tautology غیرممکن `_canFallbackToProxy` (`!X || X` در `openai_service.dart:295` و `openai_coach_turn.dart:389`)، و تایپو `GymBackendBackendBackendException` (`app_api_bridge.dart:1305`).

### د) وضعیت واقعی Flutter Web / PWA (**NO-GO — پیشنهاد تعویق انتشار وب**)
- **۳۵ فایل Dart** به‌طور مستقیم `import 'dart:io'` دارند (از جمله فایل‌های هسته‌ای `api_client.dart:1`, `app_initializer.dart:2`, `chat_screen.dart:3`, `exercise_detail_screen.dart:2`, `music_player_service.dart:3`, `notification_service.dart:4`). حتی `gymaipro_io_http_overrides.dart:1` با `import 'dart:io'` در بالای فایل، stub وب خودش را بی‌اثر کرده است.
- `lib/core/web_proxy_url.dart:26-43` تمام URLهای تصاویر/موزیک/وردپرس روی وب را به مسیر ۴۰۴ `${apiBaseUrl}/functions/v1/music-proxy` همراه با باگ `apikey=${AppConfig.apiBaseUrl}` بازنویسی می‌کند!
- **تصمیم میزگرد:** تمرکز انتشار اول روی **Android** باشد و انتشار **Web/PWA** تا حذف `dart:io`های بی‌شرط، جایگزینی `WebProxyUrl` با CORS صحیح روی `dl.gymaipro.ir`، انتقال Refresh Token به کوکی `HttpOnly` و افزودن CSP/SRI به تعویق بیفتد.

---

## ۳. ممیزی DevOps، اسکریپت‌های بیلد، وابستگی‌ها و زنجیره تامین

### الف) زیرساخت CI/CD و کانتینر (۰٪ موجود)
- هیچ فایل `.github/workflows/*`، `Dockerfile`، `.dockerignore`، `docker-compose.yml`، `fastlane` یا `codemagic.yaml` وجود ندارد.
- پوشه `backend/.local/` حاوی ۷۴۸+ مگابایت Android NDK و لاگ Dart است؛ فایل `Microsoft/Windows/PowerShell/ModuleAnalysisCache` در ریشه مخزن افتاده است.

### ب) باگ‌های تاییدشده در اسکریپت‌های بیلد و عملیات (`scripts/`)
| فایل (`file:line`) | مشکل واقعی تاییدشده |
|---|---|
| `scripts/build-web.ps1:29,62` | به اپراتور می‌گوید `OPENAI_API_KEY` را داخل `env.web.json` بگذارد (فاجعه امنیتی!) و اسکریپت ناموجود `deploy-edge-functions.ps1` را پیشنهاد می‌دهد |
| `scripts/run-web-debug.ps1:24` | اسکریپت ناموجود `scripts\generate-env-web.ps1` را صدا می‌زند |
| `scripts/build-android-release.ps1` + `android/app/build.gradle.kts:58-68` | `abiFilters += listOf("arm64-v8a")` با `-SplitPerAbi` تضاد دارد و دستگاه‌های ۳۲ بیتی را حذف می‌کند؛ Android Lint خاموش است (`checkReleaseBuilds = false`)؛ بدون `--obfuscate --split-debug-info` و بدون گیت تست/آنالیز |
| `scripts/setup-android-keystore.ps1:45-60` | رمز کی‌استور را به‌صورت plaintext در آرگومان CLI (`-storepass`) پاس می‌دهد |
| `scripts/fix-music-cdn-cors.sh:6-24` | بلاک `location` خام را داخل `/etc/nginx/conf.d/` می‌نویسد (خطای `nginx -t`)، CORS `*` می‌گذارد و هدر قدیمی `apikey` سوپابیس را مجاز می‌کند |
| `scripts/use-local-node.ps1` / پورت محلی | اسکریپت‌های محلی پورت `3001` را هاردکد کرده‌اند در حالی که `.env.example` پورت `3000` دارد؛ وابستگی کامل به باینری ویندوزی `node-v26.13.0-win-x64` |

### ج) پاک‌سازی وابستگی‌ها (Dependency Pruning)
- **Backend (`backend/package.json`):** حذف `bcrypt` و `@types/bcrypt` (۰ ایمپورت — وابستگی C++ سنگین در Docker!)؛ هماهنگی `engines.node` با نسخه واقعی LTS مورد استفاده در CI/Docker (فعلاً `>=26.13.0` اعلان شده در حالی که Node سیستم `24.21.0` است)؛ افزودن `helmet`, `@nestjs/throttler`, `nestjs-pino`, `ioredis`, `@socket.io/redis-adapter`, `bullmq`, `firebase-admin`, `eslint`.
- **Flutter (`pubspec.yaml`):**
  - حذف پکیج‌های با **۰ ایمپورت**: `animate_do`, `sign_in_with_apple`, `percent_indicator`, `json_annotation`, `build_runner`, `json_serializable`, `flutter_lints` (فقط `very_good_analysis` فعال است).
  - ادغام دو پکیج موازی: جمع‌کردن `http` (~۱۴ فایل) داخل `dio`؛ بررسی حذف `responsive_framework` (فقط ۴ فایل در برابر ۳۳۹ فایل `flutter_screenutil`).
  - افزودن `flutter_secure_storage`.
- **Android (`android/app/build.gradle.kts:97-99`):** حذف `okhttp:4.12.0`، `okio:3.9.0` و کتابخانه منسوخ `com.google.android.play:core:1.10.3` (۰ ارجاع در `android/app/src`).
- **فایل‌های کد مرده پرداخت فلاتر (۰ ارجاع):** حذف `lib/payment/services/payment_deeplink_guard.dart` و متدهای `chargeWallet`/`payFromWallet`/`refundToWallet` در `lib/payment/services/wallet_service.dart:139-181`.

---

## ۴. ماتریس واقعیت‌سنجی مستندات فعلی (Docs-vs-Code Drift)

| سند موجود | ادعا در مستند (`file:line`) | واقعیت کد فعلی | وضعیت |
|---|---|---|---|
| `README.md` | متن خام `"A new Flutter project."` (`:1-16`) | مونوریپو کامل Flutter + NestJS + Prisma + CF Worker | **کاملاً کهنه** |
| `docs/PUSH_NOTIFICATIONS_SETUP.md` | بک‌اند با Firebase Admin SDK پوش می‌فرستد (`:9-10`) و الگوهای SMS فعال‌اند (`:8`) | `firebase-admin` نصب نیست؛ ۰ خط کد FCM در بک‌اند؛ متدهای SMS مربی ۰ مصرف‌کننده دارند | **نادرست / گمراه‌کننده** |
| `APP_COMPREHENSIVE_DOCUMENTATION.md` | Dart `>=3.8.0`، S3، WordPress برای غذا/حرکت، ZarinPal + PHP Bridge، FCM | Dart `>=3.13.7`، دیسک محلی، کاتالوگ PostgreSQL، فقط Zibal، بدون FCM | **به‌شدت کهنه** |
| `ARCHITECTURE.md` | Coach v2 در حالت `"dry-run only"` است و ۵ فایل نام‌برده وجود دارند | `coachV2Enabled` پیش‌فرض `true` است و هیچ‌یک از آن ۵ فایل وجود ندارند | **نامنطبق** |
| `docs/chat_features.md` | جداول Supabase `public_chat_messages` و تریگر SQL | مدل‌های Prisma و `ChatService` در NestJS | **بقایای Supabase** |
| `docs/WEB_PWA_DEPLOY.md` | `localhost:3000` و `WORDPRESS_API_BASE_URL` بدون `OPENAI_USE_PROXY` | پورت ۳۰۰۱ محلی؛ نبود `OPENAI_USE_PROXY` منجر به شکست یا نشت کلید AI می‌شود | **ناامن / کهنه** |
| `docs/TOOLCHAIN_UPGRADE.md` | ادعا می‌کند خاموش‌کردن TS `strict` رد شده (`:50`) | `backend/tsconfig.json:16-20` تمامی فلگ‌های `strictNullChecks`/`noImplicitAny` را `false` کرده است | **خلاف واقعیت** |
| ریشه `v36_data.json` | فایل ۲۲۹ کیلوبایتی JSON کاتالوگ قدیمی (۲۰ از ۱۱۴ حرکت) | منسوخ‌شده توسط `backend/prisma/data/exercises.json` (۳۱۸ حرکت) | **اضافی — حذف شود** |
| `docs/LOCAL_MIGRATION_STATUS.md` و `docs/BACKEND_INTEGRATION_AUDIT.md` | ثبت صادقانه وضعیت مهاجرت محلی | دقیق و هم‌راستا با کد واقعی | **معتبر (نقطه قوت)** |
