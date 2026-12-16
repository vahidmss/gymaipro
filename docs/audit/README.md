# ممیزی جامع ۳۶۰ درجه و میزگرد مهندسی GymAI Pro

> **تاریخ ممیزی:** 2026-12-16 (۱۴۰۵/۰۹/۲۵)  
> **محدوده (Scope):** کل مخزن `d:\gymaipro` شامل اپلیکیشن Flutter (`lib/`, `android/`, `ios/`, `web/`, `test/`)، بک‌اند NestJS + Prisma (`backend/`)، Cloudflare Worker (`cloudflare/openai-relay/`)، اسکریپت‌های بیلد و عملیات (`scripts/`, `tool/`) و مستندات (`docs/`, ریشه پروژه).  
> **وضعیت اجرا پس از ممیزی (به‌روزرسانی‌شده):** **موج ۱ و موج ۲ اصلاحات امنیتی، مالی، دیتابیس `GymAI` (`7/7` مایگریشن)، پوش FCM، `ContentModule` و پاک‌سازی فلاتر با موفقیت اجرا و تایید شدند** (**۳۳/۳۳ تست بک‌اند PASS**، **۵۷۲/۵۷۲ تست فلاتر PASS**، `0` خطای بیلد/آنالیز). جزئیات کامل Before/After را در [`07_HARDENING_EXECUTION_LOG.md`](./07_HARDENING_EXECUTION_LOG.md) ببینید. *(ارزیابی زیر وضعیت Baseline اولیه پیش از اعمال اصلاحات را ثبت می‌کند.)*

---

## ۱. فهرست مستندات مرجع (`docs/audit/`)

این پوشه به عنوان **مرجع دائمی و قابل پیگیری (Living Audit Knowledge Base)** داخل پروژه ایجاد شده است تا در اسپرینت‌های آینده، ریفکتورها و ممیزی‌های بعدی قابل استناد باشد:

| سند | موضوع و کاربرد | مخاطب اصلی |
|---|---|---|
| [`01_ROUNDTABLE_360_SYNTHESIS.md`](./01_ROUNDTABLE_360_SYNTHESIS.md) | صورت‌جلسه میزگرد ۵ متخصص، راستی‌آزمایی موارد اختلافی، حذف False Positiveها، تصمیمات معماری هم‌امضا و توپولوژی هدف | تیم فنی، معمار ارشد، مالک محصول |
| [`02_SECURITY_AUDIT_AND_HARDENING.md`](./02_SECURITY_AUDIT_AND_HARDENING.md) | ممیزی کامل امنیت و تیم قرمز (OWASP API + MASVS)، پاسخ حادثه `Secret.docx`، احراز هویت، RBAC/IDOR، آپدیتر APK، کلودفلر و هاردنینگ | مهندس امنیت، تیم بک‌اند و موبایل |
| [`03_BACKEND_CLEANLINESS_AND_FLUTTER_DECOUPLING.md`](./03_BACKEND_CLEANLINESS_AND_FLUTTER_DECOUPLING.md) | پاسخ دقیق به سؤال «آیا بک‌اند تمیز و جدا از فلاتر است؟» + کالبدشکافی لایه شبیه‌ساز PostgREST/WordPress و نقشه ۳ فازی جداسازی کامل | معمار بک‌اند و معمار فلاتر |
| [`04_FINANCE_DATA_AND_CRITICAL_FLOWS.md`](./04_FINANCE_DATA_AND_CRITICAL_FLOWS.md) | ممیزی سیستم‌های مالی، اسکیما و مایگریشن‌های Prisma، قفل سطری و مهاجرت `BigInt` ریال، AI Proxy، چت Realtime، SMS و Push/FCM | مهندس مالی/دیتابیس، تیم AI و Realtime |
| [`05_FLUTTER_QUALITY_AND_DEVOPS.md`](./05_FLUTTER_QUALITY_AND_DEVOPS.md) | ممیزی ۱٬۱۶۹ فایل Dart، باگ‌های `main.dart` و قراردادهای شکسته، وضعیت Flutter Web/PWA، CI/CD، Docker، وابستگی‌ها و انحراف مستندات | تیم فلاتر و DevOps |
| [`06_MASTER_REMEDIATION_ROADMAP.md`](./06_MASTER_REMEDIATION_ROADMAP.md) | نقشه راه عملیاتی و چک‌لیست اجرایی موج ۰ تا موج ۴ (P0 تا P3) با فایل‌های دقیق، معیار پذیرش و دستور راستی‌آزمایی | کل تیم اجرایی / ورودی مستقیم `/harden-fix` |
| [`07_HARDENING_EXECUTION_LOG.md`](./07_HARDENING_EXECUTION_LOG.md) | **گزارش اجرای عملی اصلاحات موج ۱ و ۲ (Before vs After)** — تمام اصلاحات امنیتی/مالی/FCM/DB/فلاتر، شواهد تست (۳۳/۳۳ بک‌اند + ۵۷۲/۵۷۲ فلاتر) و موارد فاز بعدی | تیم فنی و ممیزی پاس دوم |
| [`08_AI_COACHING_360_AUDIT_AND_UPGRADE.md`](./08_AI_COACHING_360_AUDIT_AND_UPGRADE.md) | **ممیزی ۳۶۰ درجه و ارتقای جامع مربی هوشمند (Waves A–E)** — امنیت/سقف توکن/گارد ایمنی پروداکشن، علم تمرین و مفاصل، مغز/حافظه/سرعت، قیف فروش/UX و پاک‌سازی | مالک محصول، تیم AI، فلاتر و بک‌اند |
| [`PROJECT_AUDIT_REPORT.html`](./PROJECT_AUDIT_REPORT.html) | داشبورد تعاملی آفلاین (Dark Mode) با فیلتر بر اساس شدت، دامنه، اولویت و شواهد `FACT / INFERENCE / RECOMMENDATION` | مرور سریع مدیریتی و فنی در مرورگر |

---

## ۲. کارت امتیاز ۳۶۰ درجه (اجماع نهایی میزگرد ۵ متخصص)

| بُعد ارزیابی | متخصص مسئول | امتیاز نهایی | وضعیت انتشار |
|---|---|---:|---|
| **امنیت و تیم قرمز (Security Posture)** | Principal Security Red-Team Auditor | **4.2 / 10** | **HARD NO-GO** |
| **تمیزی معماری بک‌اند (Backend Cleanliness)** | Principal Backend Architect | **4.0 / 10** | **NEEDS REFACTOR** |
| **استقلال بک‌اند از فلاتر (Decoupling)** | Backend (3.5) + Flutter (4.5) Architects | **4.0 / 10** | **COUPLED** |
| **آمادگی تولید بک‌اند (Production Readiness)** | Principal Backend Architect | **3.0 / 10** | **HARD NO-GO** |
| **سیستم‌های مالی و یکپارچگی دیتابیس (Finance & DB)** | Principal Financial Systems Engineer | **5.5 / 10** | **HARD NO-GO (Money)** |
| **کیفیت کد فلاتر (Flutter Maintainability)** | Principal Flutter Architect | **5.5 / 10** | **CONDITIONAL (Mobile) / NO-GO (Web)** |
| **آمادگی Edge / AI / Realtime** | Principal Edge/AI/Realtime Engineer | **3.5 / 10** | **HARD NO-GO** |
| **بلوغ DevOps، انتشار و مستندات** | Principal DevOps Engineer | **3.5 / 10** | **NO-GO** |
| **میانگین کل ۳۶۰ درجه** | **اجماع ۵ متخصص** | **4.1 / 10** | **NO-GO UNTIL P0 CLEARED** |

---

## ۳. پاسخ صریح به دغدغه کلیدی: «آیا بک‌اند تمیز و جدا از فلاتر است؟»

**پاسخ کوتاه و صادقانه: خیر — هنوز نه (امتیاز استقلال: 4.0/10).**

اگرچه مهاجرت از Supabase SDK انجام شده (`0` ارجاع مستقیم به Supabase در `lib/` و `backend/src/`) و ماژول جدید مالی (`finance/`) طراحی سرور-محور محکمی دارد، اما **۴ گره واقعی** باعث شده بک‌اند نه کاملاً تمیز باشد و نه مستقل از فلاتر:

1. **وابستگی مستقیم فایل‌سیستم و تست بک‌اند به مخزن فلاتر:**
   - `backend/test/debug-accounts.test.cjs:20` مستقیماً فایل `../lib/debug/debug_test_accounts.dart` را می‌خواند (اگر `backend/` جداگانه دیپلوی/تست شود `npm test` با `ENOENT` کرش می‌کند).
   - `backend/prisma/seed.ts:136-192` و `backend/scripts/prepare-catalog-snapshot.cjs:23` به فایل‌های خارج از `backend/` (`../../v36_data.json` و `../lib/services/*.json`) وابسته‌اند.
   - پوشه `backend/.local/` بیش از **۷۴۸ مگابایت** آرتیفکت Android NDK و لاگ‌های Dart را در خود نگه داشته است.
2. **معماری دو-نسلی (Two-Era Monolith) با لایه شبیه‌ساز PostgREST/WordPress:**
   - روی اسکلت REST اولیه (`users`, `workouts`, `nutrition`, `trainers`, `wallet`, `payments`, `gamification`, `admin`)، یک لایه بزرگ شبیه‌سازی جدول‌های Supabase (`/client/data/:kind`، `/client/community/:kind`، `/finance/resources/:kind`، `/functions/openai-chat`) و فرمت WordPress (`title: { rendered }`, `featured_image`, `meta`) سوار شده است.
   - **۷۰ از ۹۲ هندلر `@Body()` (۷۶.۱٪)** از `any` یا `Record<string, any>` استفاده می‌کنند و `ValidationPipe` را عملاً دور می‌زنند.
3. **دور زدن بک‌اند توسط فلاتر در بخش‌های کلیدی:**
   - `AppConfig.openaiUseProxy` به‌طور پیش‌فرض `false` است (`lib/config/app_config.dart:175-183`) و مسیر مستقیم OpenAI با کلید سمت کلاینت هنوز زنده است.
   - `PatternSmsService` در موبایل نیتیو هنوز می‌تواند با یوزرنیم/پسورد پنل پیامک مستقیماً به Payamak وصل شود (`ClientSecretGuard` فقط روی وب جلوی آن را می‌گیرد).
   - ۲۷ فایل فلاتر (۱۶۶ ارجاع) هنوز مستقیماً به WordPress REST و حتی اسکرپینگ HTML (`motivational_video_service.dart`) یا ETL کاتالوگ از موبایل ادمین (`exercise_sync_service.dart`) متصل‌اند.
   - ۵ مسیر `/api/functions/*` که فلاتر صدا می‌زند روی بک‌اند وجود ندارند (۴۰۴ قطعی) و رویداد `finance_changed` در `SocketService` کلاینت ثبت نشده و بی‌صدا حذف می‌شود.
4. **موانع مقیاس‌پذیری پروداکشن در بک‌اند:**
   - یک قفل سراسری PostgreSQL (`pg_advisory_xact_lock(725310491)`) کل نوشتن‌های مالی، کاتالوگ، ریفرال و ادمین را تک‌نخی (Serialize) کرده است.
   - اندپوینت عمومی `@Public() GET /api/gamification/leaderboard` تا **۷٬۰۰۱ کوئری SQL** در هر درخواست اجرا می‌کند (خطر DoS بدون لاگین).
   - نبود Redis (برای Socket.IO، Throttler و قفل‌های AI)، ذخیره فایل روی دیسک محلی `.local/uploads`، نبود `Dockerfile` و CI/CD.

> **خبر خوب:** تمام ۶ اندپوینت قدیمی و ناامن بک‌اند (`POST /workouts/exercises/custom`، `POST /nutrition/foods`، `GET /users/search`، `/workouts/programs*`، `/nutrition/plans*`، `POST /payments/request`) در کل کد فلاتر **۰ مصرف‌کننده فعال** دارند و می‌توان بلافاصله آن‌ها را حذف یا قفل کرد. همچنین کل وابستگی فلاتر به لایه shim فقط در **۳۶ فایل** خلاصه شده است و در ۳ فاز منظم (۵ تا ۸ هفته) قابل جداسازی کامل است. جزئیات کامل در [`03_BACKEND_CLEANLINESS_AND_FLUTTER_DECOUPLING.md`](./03_BACKEND_CLEANLINESS_AND_FLUTTER_DECOUPLING.md).

---

## ۴. خلاصه آماری یافته‌های غیرتکراری (Deduplicated Register)

| شدت (Severity) | تعداد کل یافته‌های مستقل | نمونه بحرانی‌ترین موارد |
|---|---:|---|
| **CRITICAL (P0)** | **11** | افشای `Secret.docx` در تاریخچه گیت (`b0b3c505`)؛ fallback هاردکد `JWT_REFRESH_SECRET`؛ افشای fail-open کد `devCode`؛ نبود Rate Limit/Lockout و ابطال توکن؛ Double-Spend در `cancelPurchase()`؛ گیر افتادن وجوه Zibal در `fulfill()`/کد `201`؛ باگ ۱۰ برابری تومان/ریال در کیف‌پول ادمین؛ قفل‌شدن دائمی حساب مربیان در سقف ۱ میلیارد ریال (`INT4`)؛ DoS ۷٬۰۰۱ کوئری روی Leaderboard؛ قفل سراسری `pg_advisory_xact_lock`؛ بای‌پس `ZIBAL_MERCHANT_ID="zibal"` در پروداکشن |
| **HIGH (P1)** | **15** | آپدیتر APK بدون HTTPS/Hash + `usesCleartextTraffic="true"`؛ دورزدن moderation کاتالوگ توسط مربی (`is_public`) + `POST /nutrition/foods` بدون RBAC؛ مسیر مستقیم `OPENAI_API_KEY` و `PatternSmsService` در کلاینت؛ بای‌پس ۱۲۰ روزه OpenAI نامحدود (`coach_pro`) و حذف `dto.injuries`؛ عدم ارسال `X-Relay-Secret` به Cloudflare Worker؛ نبود Push/FCM در بک‌اند و گزارش دروغین `true` در فلاتر؛ چک‌نکردن `RetStatus` پیامک Payamito؛ توکن متنی در `SharedPreferences`/`localStorage` و نبود CSP/SRI؛ Swagger باز + نبود Helmet + CORS `*` سوکت؛ ۱٬۰۰۱ کوئری چت + برش ۵٬۰۰۰ ردیفی RAM؛ ۵ باگ dispose سینگلتون در `main.dart`؛ کلید idempotency مانده ۱۵ دقیقه‌ای در فلاتر؛ شکستگی Flutter Web (`35` فایل `dart:io` + `WebProxyUrl`)؛ `Float` تومان + `ON DELETE CASCADE` در `wallets`؛ نبود CI/CD و Docker |
| **MEDIUM (P2)** | **11** | نشت شماره موبایل مربی در روت‌های قدیمی؛ `storage.service.ts` prefix `contains` ACL و نبود magic-byte صوت/ویدیو؛ broadcast سراسری `presence_update`؛ Cloudflare Worker `/v1/*` و مقایسه غیرثابت‌زمان؛ PAN ۱۶ رقمی شتاب به‌صورت plaintext؛ قراردادهای شکسته پنل تخفیف/لاگ ادمین؛ دوگانگی قیمت‌گذاری مربی و `profile_id` vs `auth_id`؛ `url_launcher` بدون allowlist و `gymaipro://`؛ باگ `String.fromEnvironment` غیرثابت و دیفالت `10.0.2.2:3001` در Release؛ افتادن رویداد `finance_changed` و ۴۰۰ قطعی `friendship_requests`؛ انحراف شدید مستندات فعلی |
| **LOW / INFO (P3)** | **5** | ۷۰/۹۲ هندلر `@Body: any` و غیرفعال بودن TypeScript `strict`؛ ۵٬۴۶۰ مورد `info` در `flutter analyze` (از جمله ۵۷۲ future رهاشده و ۱٬۳۹۲ `catch` عمومی)؛ ۲۱۵ فایل فلاتر بالای ۴۰۰ خط (۴۶ فایل بالای ۱٬۰۰۰ خط)؛ وابستگی‌های بی‌استفاده (`bcrypt`, `animate_do`, `sign_in_with_apple`, `percent_indicator`, `json_annotation`, `play:core`)؛ فایل‌های اضافی ریشه (`v36_data.json` و `README.md` خام) |

---

## ۵. نتایج واقعی بیس‌لاین‌های فنی (اجراشده روی مخزن)

| بررسی (Baseline Check) | دستور اجراشده | نتیجه | آمار و توضیحات دقیق |
|---|---|---|---|
| **Backend Build** | `npm --prefix backend run build` | **PASS** | `nest build` با کد خروج `0` |
| **Backend Typecheck** | `npx tsc -p backend/tsconfig.json --noEmit` | **PASS** | `0` خطا *(توجه: `strictNullChecks: false` و `noImplicitAny: false`)* |
| **Backend Tests** | `npm --prefix backend test` | **PASS** | **۲۲ از ۲۲ پاس** (`0` fail, `0` skip, `11.2s`) *(وابسته به `../lib/debug/debug_test_accounts.dart`)* |
| **Flutter Tests** | `flutter test --no-pub` | **PASS** | **۵۷۱ از ۵۷۱ پاس** (`0` fail, `0` skip, `3m32s`) |
| **Flutter Analyze** | `flutter analyze --no-pub` | **WARN (Infos)** | `0` error، `0` warning، **۵٬۴۶۰ info** (۱٬۹۰۹ constructor shorthand، ۱٬۳۹۲ `avoid_catches_without_on_clauses`، ۴۸۷ `discarded_futures`، ۸۵ `unawaited_futures`) |
| **Integration Audit** | `node tool/audit_backend_integration.cjs` | **PASS (Static)** | ۲۱۰ عملیات بک‌اند، ۶۲ جدول، ۴۵۴ call-site جدول (۳ مورد بدون روت)، ۱۳ نام RPC، ۵ نام Function (فقط DB محلی حین اجرا خاموش بود -> `P1008`) |
| **Codebase Metrics** | اسکنر ایستا (`repo_metrics.cjs`) | **INFO** | Flutter: ۱٬۱۶۹ فایل (۲۹۴٬۱۶۸ خط، ۲۱۵ فایل >۴۰۰ خط، ۴۶ فایل >۱٬۰۰۰ خط)؛ Backend: ۹۶ فایل TS (۱۱٬۳۱۳ خط، ۴ فایل >۴۰۰ خط، ۱۷ ماژول) |
| **Git Secret History** | `git log --all --name-only` | **CRITICAL** | `Secret.docx` در کامیت `b0b3c5055` ثبت شده؛ `.env*`، `key.properties` و `firebase-service-account.json` هرگز وارد گیت نشده‌اند |

---

## ۶. نقاط قوت واقعی پروژه (تاییدشده در کد)

1. **زیرساخت مالی جدید سرور-محور (`backend/src/modules/finance/`):** محاسبه کامل قیمت و تخفیف در سرور، محافظ تغییر قیمت (`expectedAmountRial`)، کلیدهای idempotency با SHA-256 `requestHash`، `CHECK` constraintها و `ON DELETE RESTRICT` در مایگریشن `202611040003_finance` و عدم اعتماد به پارامترهای دیپ‌لینک زیبال در کلاینت.
2. **امنیت آپلود فایل (`StorageService`):** بررسی magic-byte برای تصاویر و PDF، نام‌گذاری UUID، جلوگیری از Path Traversal، حذف `.svg`/`.html`، الزام پیشوند `userId/` و هدر `X-Content-Type-Options: nosniff`.
3. **پشتوانه تست سبز و مستندسازی صادقانه مهاجرت:** ۵۷۱ تست واحد فلاتر و ۲۲ تست قراردادی بک‌اند کاملاً سبز هستند؛ `docs/LOCAL_MIGRATION_STATUS.md` و `tool/audit_backend_integration.cjs` شفافیت خوبی ایجاد کرده‌اند.
4. **کنترل همزمانی منظم در ماژول‌های جدید اجتماعی/چت:** قفل‌گذاری دوتایی کاربران با ترتیب ثابت (`ORDER BY id FOR UPDATE`) برای جلوگیری از deadlock و idempotency پیام‌ها با `client_message_id`.
5. **تلاش خوب در رفرش توکن همزمان فلاتر و پالایش گزارش کرش:** Coalescing رفرش ۴۰۱ در `ApiClient` و حذف خودکار توکن‌ها و شماره‌موبایل در `CrashReportService`.

---

## ۷. محدودیت‌های ممیزی (Audit Limitations)

1. **عدم اجرای تست نفوذ پویا (DAST) و اسکن CVE آنلاین:** اسکن `npm audit` / `dart pub outdated` به دلیل عدم دسترسی شبکه در محیط ایزوله اجرا نشد؛ تمامی یافته‌ها بر پایه تحلیل استاتیک عمیق کد واقعی و اجرای بیس‌لاین‌های آفلاین هستند.
2. **عدم دسترسی به دیتابیس زنده و زیرساخت پروداکشن:** دیتابیس PostgreSQL محلی حین اجرا خاموش بود (`P1008`) و کانفیگ واقعی Nginx سرور پروداکشن، تنظیمات Cloudflare Dashboard و محدودیت‌های کلید GCP در خارج از این مخزن قرار دارند.
3. **حفظ کامل حریم اسرار:** محتوای خام فایل‌های `.env`، `backend/.env`، `secrets/firebase-service-account.json` و مقادیر اسرار داخل `Secret.docx` هرگز استخراج یا ثبت نشده‌اند (فقط دسته‌بندی کلیدها/وجود ریسک بررسی شده است).
4. **عدم اجرای `flutter build web` و بیلد APK روی دستگاه:** وضعیت وب و اندروید از روی تحلیل کد (`dart:io`, `web_proxy_url.dart`, `build.gradle.kts`, `AndroidManifest.xml`) و اسکریپت‌های بیلد احصا شده است.
