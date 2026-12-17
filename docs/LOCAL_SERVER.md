# اجرای GymAI روی سیستم محلی

حساب‌های آزمایشی ورزشکار، مربی و ادمین و روش استفاده از پنل دیباگ در [DEBUG_TEST_ACCOUNTS.md](DEBUG_TEST_ACCOUNTS.md) ثبت شده‌اند. ساخت آن‌ها جدا از migration و seed عمومی، با `npm.cmd run seed:debug` در پوشهٔ `backend` انجام می‌شود.

تنظیم فعلی: دیتابیس مستقل `GymAI` روی `127.0.0.1:5432`، بک‌اند روی
`http://127.0.0.1:3001/api`. برای اجرای هم‌زمان با Niventa از پورت ۳۰۰۱
استفاده می‌شود. هیچ داده یا تنظیمی در پروژه Niventa تغییر نمی‌کند.

نسخه وب ساخته‌شده را می‌توان مستقل از Flutter dev server اجرا کرد:

```powershell
flutter build web --no-pub --dart-define-from-file=.env.local
node scripts/serve-local-web.cjs
```

آدرس این نسخه `http://127.0.0.1:8081` است؛ بک‌اند ۳۰۰۱ هم باید فعال باشد.

## اجرا

### Run مستقیم از VS Code یا Cursor و Hot Reload

الگوی ۶ پروفایل اجرای Niventa عیناً برای GymAI Pro پیاده‌سازی شده است (با پورت جداگانهٔ بک‌اند `3001` و پورت وب `7358` برای عدم تداخل با نیونتا).

سه پروفایل «بک‌اند محلی، دیتابیس سرور» پیش از اجرا، تونل SSH پورت `5433` را باز یا بررسی می‌کنند و NestJS را روی `127.0.0.1:3001` با اولویت `backend/.env.local.dev-prod` بالا می‌آورند (ابتدا از `backend/.env.local.dev-prod.example` کپی بگیرید و رمز `gymaipro_app` را قرار دهید). این حالت مستقیم روی دیتابیس سرور `gymaipro` می‌نویسد. سه پروفایل «بک‌اند و دیتابیس سرور» بدون نیاز به بک‌اند محلی به `https://api.gymaipro.ir` متصل می‌شوند (در حالت وب از پراکسی توسعهٔ `web_dev_config.yaml` استفاده می‌شود).

| لانچ در Run and Debug | دستگاه | آدرس API |
|---|---|---|
| وب — بک‌اند محلی، دیتابیس سرور | Chrome (`127.0.0.1:7358`) | `http://127.0.0.1:3001/api` |
| وب — بک‌اند و دیتابیس سرور | Chrome (`127.0.0.1:7358`) | `http://127.0.0.1:7358/api` (پراکسی به `api.gymaipro.ir`) |
| امولاتور — بک‌اند محلی، دیتابیس سرور | `emulator-5554` | `http://10.0.2.2:3001/api` |
| امولاتور — بک‌اند و دیتابیس سرور | `emulator-5554` | `https://api.gymaipro.ir/api` |
| گوشی USB — بک‌اند محلی، دیتابیس سرور | تنها گوشی USB متصل (انتخاب خودکار) | `http://127.0.0.1:3001/api` پس از `adb reverse tcp:3001` |
| گوشی — بک‌اند و دیتابیس سرور | تنها گوشی USB متصل (انتخاب خودکار) | `https://api.gymaipro.ir/api` |

برای دو لانچ گوشی، کافی است گوشی را با USB متصل کنید و USB Debugging روشن باشد؛ پیش‌اجرا (`flutter select usb phone device`) شناسهٔ تنها گوشی فیزیکی را از `flutter devices` می‌خواند و خودکار در `.vscode/launch.json` می‌نویسد (امولاتورها نادیده گرفته می‌شوند). اسکریپت‌های CLI معادل نیز در `scripts/phone-dev.ps1` و `scripts/tunnel-db.ps1` آماده‌اند. ذخیرهٔ فایل Dart در نشست Debug باعث Hot Reload می‌شود؛ پس از تغییر پروفایل Run، نشست فعلی را Stop کرده و دوباره Launch کنید.

ابزار Android با Flutter نصب‌شده هماهنگ شده:
Gradle `9.3.1`، AGP `9.1.1`، Kotlin `2.4.0` و JVM target `17`.
سرور و اسکریپت‌های Run از Node `26.13.0` و npm `12.2.1` محلی پروژه استفاده می‌کنند.
جزئیات نسخه‌ها و محدودیت‌های سازگاری در [TOOLCHAIN_UPGRADE.md](TOOLCHAIN_UPGRADE.md) ثبت شده‌اند.
محدودیت `arm64-v8a` فقط برای release اعمال می‌شود تا build دیباگ روی
امولاتور `x86_64` هم قابل اجرا باشد.

این پروفایل پیش از ارتقای ابزارها با build و نصب واقعی روی `emulator-5554` بررسی شده و Hot Reload
با موفقیت اجرا شده است. نتیجهٔ بیلد پس از ارتقا در سند ابزارها ثبت می‌شود. آمار تست‌ها و وضعیت فعلی اتصال در
[LOCAL_MIGRATION_STATUS.md](LOCAL_MIGRATION_STATUS.md) آمده است.
تنظیمات دسترسی اپ اکنون API مشخص و محدود به مجوز دارد؛ اجرای SQL دلخواه
از موبایل بخشی از قرارداد سرور نیست.

تنظیمات Run از `.env` ریشه یا `env.web.json` استفاده نمی‌کنند؛ آدرس API،
Socket و health به‌صورت یکسان در پروفایل‌های محلی تعریف شده‌اند. بدون
`dart-define` هم پیش‌فرض Android روی `10.0.2.2:3001` و پیش‌فرض دسکتاپ و وب
روی `127.0.0.1:3001` است. برای اجرای CLI، بک‌اند باید قبلاً اجرا شده باشد
یا از اسکریپت زیر استفاده شود.

از ریشه پروژه در PowerShell:

```powershell
.\scripts\run-local.ps1 -Target check
.\scripts\run-local.ps1 -Target web
```

اجرای فقط بک‌اند (اگر قبلاً اجرا نشده باشد در همان ترمینال فعال می‌ماند):

```powershell
.\scripts\run-local.ps1 -Target backend
```

برای توسعه با watch و دیدن لاگ زنده و OTP توسعه، پس از توقف سرور پس‌زمینه اجرا کنید:

```powershell
.\scripts\stop-local-backend.ps1
.\scripts\start-local-backend.ps1
```

برای شبیه‌ساز اندروید:

```powershell
.\scripts\run-local.ps1 -Target android
```

این دستور آدرس میزبان را `10.0.2.2` می‌گذارد. برای گوشی USB به‌جای
این آدرس از reverse استفاده کنید:

```powershell
adb reverse tcp:3001 tcp:3001
.\scripts\run-local.ps1 -Target android -Device YOUR_DEVICE_ID -ApiHost 127.0.0.1
```

برای ویندوز، اگر ابزار ساخت Flutter Windows نصب است:

```powershell
.\scripts\run-local.ps1 -Target windows
```

اسکریپت اجرا، اتصال دیتابیس را بررسی می‌کند، در صورت نیاز بک‌اند را build و
اجرا می‌کند، سپس Flutter را با تنظیمات `.env.local` بالا می‌آورد. فایل
`.env.local` تنها آدرس‌های عمومی کلاینت و پرچم قابلیت‌ها را دارد. رمزهای
دیتابیس و کلیدهای JWT فقط در `backend/.env` قرار می‌گیرند؛ هر دو فایل از
Git کنار گذاشته شده‌اند. لاگ اجرای پس‌زمینه در `backend/.local/` است.

## بررسی سرویس و تست

### دیدن لاگ و کد OTP

اگر بک‌اند را Run در IDE در پس‌زمینه روشن کرده است، در یک ترمینال جدا:

```powershell
Get-Content D:\gymaipro\backend\.local\server.log -Tail 30 -Wait
```

وقتی از اپ درخواست کد می‌دهید، خط `[LOCAL OTP] شماره -> کد` ظاهر می‌شود.
این نمایش فقط با `NODE_ENV=development` و `SMS_TRANSPORT=console` فعال است.
برای اجرای بک‌اند در ترمینال خودتان، ابتدا نمونه پس‌زمینه را متوقف کنید:

```powershell
cd D:\gymaipro
.\scripts\stop-local-backend.ps1
. .\scripts\use-local-node.ps1
cd backend
npm.cmd run start:dev
```

این حالت تغییرات TypeScript را watch می‌کند و لاگ‌ها را همان‌جا نشان می‌دهد.
برای توقف آن `Ctrl+C` بزنید. اگر نمونه watch دیگری در ترمینال دارید، ابتدا
همان نشست را با `Ctrl+C` ببندید.

- سلامت واقعی دیتابیس و API: `http://127.0.0.1:3001/api/health`
- مستندات API: `http://127.0.0.1:3001/api/docs`

```powershell
cd backend
npm.cmd run check:local
npm.cmd test
npm.cmd run test:local
```

`test:local` فقط روی دیتابیس محلی با نام دقیق `GymAI` اجرا می‌شود. حساب‌های
موقت می‌سازد، ثبت‌نام و جداسازی داده دو حساب را از مسیر HTTP بررسی می‌کند
و فقط رکوردهای همان اجرای تست را پاک می‌کند.

در تنظیم محلی `SMS_TRANSPORT=console` و `NODE_ENV=development` است؛ پیامک
واقعی ارسال نمی‌شود. پاسخ `send-otp` فیلد `devCode` دارد و در ترمینال debug
Flutter دیده می‌شود. از همان کد شش‌رقمی برای ورود استفاده کنید. شبیه‌ساز
پیامک در حالت production فعال نمی‌شود. پرداخت و Firebase در `.env.local`
خاموش هستند.

پروفایل‌های Run محلی `OPENAI_USE_PROXY=true` دارند. برای فعال شدن پاسخ ابری، فقط `OPENAI_API_KEY` در `backend/.env` تنظیم شود و بک‌اند دوباره اجرا شود. مدل باید در فهرست مجاز سرور باشد. کلید در فایل Flutter قرار نمی‌گیرد. نبود کلید روی مسیر ابری پاسخ 503 دارد؛ بخش‌هایی که موتور محلی دارند از fallback استفاده می‌کنند.

خرید AI و مربی، کیف پول، تخفیف و برداشت از `/api/finance` استفاده می‌کنند. برای اجرای تست‌های مالی با حساب‌های موقت:

```powershell
cd D:\gymaipro
. .\scripts\use-local-node.ps1
cd backend
npm.cmd run test:finance
npm.cmd run test:finance-http
```

این تست‌ها فقط دیتابیس محلی توسعه با نام `GymAI` را می‌پذیرند. تست HTTP به بک‌اند روشن نیاز دارد. نتیجهٔ فعلی بررسی‌ها در [LOCAL_MIGRATION_STATUS.md](LOCAL_MIGRATION_STATUS.md) است.

در نسخه وب release، کد در ترمینال Flutter چاپ نمی‌شود؛ در DevTools مرورگر،
بخش Network، پاسخ درخواست `send-otp` شامل `devCode` است. برای تست راحت‌تر
ثبت‌نام و مشاهده کد در ترمینال، از `run-local.ps1 -Target web` استفاده کنید.

## تغییر ساختار دیتابیس

مدل‌ها در `backend/prisma/schema.prisma` و تاریخچه اولیه در
`backend/prisma/migrations/202611030001_initial/` هستند. جدول‌های اولیه فقط
پس از بررسی خالی‌بودن دیتابیس مقصد ساخته شدند. برای یک دیتابیس محلی تازه:

```powershell
cd backend
npm.cmd run prisma:generate
npm.cmd run prisma:deploy
npm.cmd run prisma:seed
```

این migration اولیه برای دیتابیس خالی است. برای دیتابیس دارای جدول یا داده
باید ابتدا تطبیق schema و baseline انجام شود؛ از reset برای اتصال استفاده
نکنید. فرمان `prisma:seed` اکنون `prisma/bootstrap.ts` را اجرا می‌کند: فقط
مربی سیستمی `gymai_trainer`، ۳۱۸ تمرین و ۱۵۱ خوراکی با شناسه‌های اصلی.
اجرای دوباره رکورد تکراری نمی‌سازد و نقش یا موجودی حساب‌های شما را عوض نمی‌کند.
فایل قدیمی `prisma/seed.ts` برای مراجعه حفظ شده؛ آن را مستقیم اجرا نکنید، چون
دادهٔ نمایشی و حساب مدیر می‌سازد.

اگر Prisma هنگام generate خطای قفل DLL داد، ابتدا همین بک‌اند را متوقف کنید؛
سپس generate و deploy و seed را اجرا و بک‌اند را دوباره روشن کنید.

## تست مراحل اول و دوم اتصال

از ریشه پروژه، fixture برنامه را با سازندهٔ واقعی Dart تولید کنید:

```powershell
flutter test test/workout_log/beginner_local_catalog_test.dart --dart-define=STARTER_FIXTURE_OUTPUT=.local/integration-audit/starter-fixture.json
cd backend
npm.cmd test
npm.cmd run test:local
npm.cmd run test:integration
```

تست یکپارچه با سه حساب موقت، شناسهٔ عمومی و قدیمی پروفایل، حریم خصوصی،
محدودیت ورود حساب سیستمی، نصب هم‌زمان مبتدی، رابطه با مربی AI، ماندگاری
انتخاب برنامه، حذف و نصب مجدد و مجوز پیام‌رسانی HTTP و Socket.IO را بررسی
می‌کند. فقط رکوردهای همان اجرای تست پاک می‌شوند.

قراردادهای افزوده‌شده، همگی نیازمند JWT هستند:

| مسیر | کاربرد |
|---|---|
| `GET /api/client/profiles` | پروفایل کامل خود کاربر؛ اطلاعات عمومیِ مجاز دیگران با فیلتر id، username یا role |
| `GET /api/client/exercises` | کاتالوگ محلی با قالب موردنیاز Flutter |
| `GET /api/client/foods` | غذاها و فرادادهٔ تغذیه از PostgreSQL |
| `POST /api/client/starter-program` | نصب و فعال‌سازی اتمیک برنامهٔ مبتدی و ثبت شاگردی |
| `POST /api/client/starter-program/activate` | فعال‌سازی مجدد برنامهٔ مبتدی موجود |

شناسهٔ خارجی و `auth_user_id` هر دو `User.id` هستند. جستجو با `Profile.id`
قدیمی نیز پشتیبانی می‌شود؛ شماره تلفن، وضعیت پزشکی، اندازه‌ها و انتخاب برنامه
در پاسخ پروفایل سایر کاربران ارسال نمی‌شوند.

Snapshot کاتالوگ‌ها در `backend/prisma/data/` است؛ اجرای عادی اپ به WordPress
برای گرفتن فهرست نیاز ندارد. فایل تصویر و ویدئو همچنان از URL اصلی بارگیری
می‌شود. هنگام تهیهٔ snapshot گواهی دامنهٔ اصلی منقضی بود؛ TLS کلاینت یا سیستم
تغییر نکرده است. این snapshot شامل دادهٔ عمومی و بدون اطلاعات ورود است.

## محدوده بررسی

مسیرهای اصلی ورود، پروفایل، برنامه تمرینی و غذایی و لاگ روزانه، با قالب
داده فعلی Flutter پشتیبانی می‌شوند. سند روزانه شامل سوپرست‌ها، زمان‌ها و
مکمل‌ها حفظ می‌شود و دسترسی بر اساس کاربر JWT محدود است. ذخیره برنامه توسط
مربی برای کاربر دیگر نیازمند رابطه تاییدشده مربی و ورزشکار است.

وضعیت فعلی بخش‌های منتقل‌شده، آزمون‌ها و محدودیت‌های مالی و سرویس‌های بیرونی
در [LOCAL_MIGRATION_STATUS.md](LOCAL_MIGRATION_STATUS.md) ثبت شده است.
API با تنظیم پیش‌فرض روی loopback است؛ دسترسی از LAN به تنظیم آدرس گوش‌دادن
و مبداهای مجاز متناسب با شبکه نیاز دارد.
