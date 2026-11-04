# اجرای GymAI روی سیستم محلی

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

الگوی اجرای Niventa برای این پروژه تنظیم شده است. در Run and Debug، پروفایل
`GymAI - Emulator (local + hot reload)` را انتخاب کنید و `F5` بزنید.
این پروفایل روی امولاتور فعلی `emulator-5554` اجرا می‌شود؛ اگر شناسه
امولاتورتان عوض شد، `deviceId` در `.vscode/launch.json` را تغییر دهید.

قبل از اجرای Flutter، Task مربوط به `scripts/ensure-local-backend.ps1`
سلامت API و PostgreSQL را بررسی می‌کند و اگر سرور اجرا نباشد، بک‌اند را
build و در پس‌زمینه اجرا می‌کند. اپ در حالت Debug به
`http://10.0.2.2:3001/api` وصل می‌شود. ذخیره فایل Dart در نشست Debug،
Hot Reload را فعال می‌کند؛ برای تغییر `dart-define` یا تنظیمات راه‌اندازی
باید نشست را متوقف کرده و دوباره Run کنید.

پروفایل `GymAI - Android / USB (local via adb reverse)` برای دستگاه انتخاب‌شده
در IDE است و قبل از اجرا، پورت ۳۰۰۱ دستگاه‌های Android متصل را forward
می‌کند. پروفایل `GymAI - Chrome (local + hot reload)` هم برای وب آماده است.

ابزار Android نیز با تنظیمات پروژه Niventa و Flutter نصب‌شده هماهنگ شده:
Gradle `9.3.1`، AGP `8.11.1`، Kotlin `2.2.20` و JVM target `17`.
محدودیت `arm64-v8a` فقط برای release اعمال می‌شود تا build دیباگ روی
امولاتور `x86_64` هم قابل اجرا باشد.

این پروفایل با build و نصب واقعی روی `emulator-5554` بررسی شده و Hot Reload
با موفقیت اجرا شده است. تحلیل تنظیمات شبکه بدون خطا و هشدار و ۱۳ تست مرتبط
با آدرس‌ها و health check نیز پاس شده‌اند. پیام‌های ۴۰۴ بعضی APIهای قدیمی
مثل `app_runtime_controls` و `exec_sql` از بخش‌های باقی‌مانده مهاجرت بک‌اند
هستند؛ اتصال Run به API و مسیر اصلی شروع اپ برقرار است.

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
```

این migration اولیه برای دیتابیس خالی است. برای دیتابیس دارای جدول یا داده
باید ابتدا تطبیق schema و baseline انجام شود؛ از reset برای اتصال استفاده
نکنید. اسکریپت seed موجود پروژه بخشی از این راه‌اندازی نیست و اجرا نشده است.

## محدوده بررسی

مسیرهای اصلی ورود، پروفایل، برنامه تمرینی و غذایی و لاگ روزانه، با قالب
داده فعلی Flutter پشتیبانی می‌شوند. سند روزانه شامل سوپرست‌ها، زمان‌ها و
مکمل‌ها حفظ می‌شود و دسترسی بر اساس کاربر JWT محدود است. ذخیره برنامه توسط
مربی برای کاربر دیگر نیازمند رابطه تاییدشده مربی و ورزشکار است.

قابلیت‌های قدیمی مبتنی بر RPC و functions هنوز به‌طور کامل به NestJS منتقل
نشده‌اند؛ به‌خصوص اعلان‌ها، قابلیت‌های اجتماعی، برخی آمارها و مسیرهای AI و
پرداخت به بررسی جداگانه نیاز دارند. اجرای لوکال این مسیرهای اصلی، تایید
آمادگی همه قابلیت‌ها برای انتشار عمومی نیست. با تنظیم پیش‌فرض، API فقط روی
loopback در دسترس است؛ دسترسی از LAN به تنظیم آدرس گوش‌دادن و مبداهای مجاز
متناسب با شبکه نیاز دارد.
