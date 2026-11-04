# ارتقای ابزارها و وابستگی‌ها — ۲۰۲۶-۱۱-۰۴

این مرحله پیش از ادامهٔ مهاجرت قابلیت‌ها انجام شد. نسخه‌های نیونتا فقط برای مقایسه خوانده شدند و فایل‌های آن پروژه تغییر نکردند.

## مقایسه با نیونتا

پروژهٔ `D:\Niventa` از Flutter مشترک سیستم استفاده می‌کند و بخشی از پکیج‌های آن قبلاً ارتقا یافته‌اند. بک‌اند آن NestJS 12.3.2 و Prisma 7.10.1 داشت، اما TypeScript آن هنوز 5.9 بود؛ در این پروژه حداقل TypeScript 6 موردنیاز Nest 12 رعایت شد. تنظیمات Android نیونتا همچنان AGP 8.11.1 و Kotlin 2.2.20 داشت، بنابراین صرف کپی آن به معنی به‌روزشدن این پروژه نبود. pin مخصوص `path_provider_android 2.2.22` در نیونتا نیز دیده شد؛ نیاز به آن باید با اجرای واقعی نسخهٔ جدید این اپ بررسی شود.

## نسخه‌ها

| بخش | قبل | نسخهٔ انتخاب‌شده |
|---|---|---|
| Flutter stable مشترک سیستم | 3.47.9 | 3.47.9؛ `flutter upgrade --verify-only` تأیید کرد به‌روز است |
| Dart همراه Flutter | 3.13.7 | 3.13.7 |
| Node در محیط این پروژه | 24.21.0 سیستم | 26.13.0 LTS، محلی در `backend/.local/tools` |
| npm در محیط این پروژه | 11.19.0 سیستم | 12.2.1 محلی |
| NestJS | 10.4.22 | 12.3.3 |
| Nest Config | 3.x | 12.1.0؛ بررسی نهایی رجیستری یک ارتقای دیگر پیدا کرد |
| Prisma و درایور pg | 6.19.3 | 7.10.1، همراه `@prisma/adapter-pg` |
| TypeScript | 5.9.3 | 6.0.3 |
| dotenv بک‌اند | وابستگی غیرمستقیم | 18.0.9 مستقیم؛ quiet برای خروجی پورت/JSON |
| Gradle | 9.3.1 all با wrapper قدیمی 2.10 | 9.3.1 bin؛ wrapper و توزیع هر دو با checksum رسمی تأیید شدند |
| Android Gradle Plugin | 8.11.1 | 9.1.1؛ اصلاحیهٔ لازم برای SDK 37.0 |
| Kotlin Gradle Plugin | 2.2.20 | 2.4.0 |
| Google Services | 4.4.4 | 4.5.0 |
| Firebase Android BoM | 32.7.0 | 35.1.0 |
| Android desugaring | 2.1.4 | 2.1.5 |
| JDK | Android Studio JBR 21 | همان نسخهٔ سازگار با Gradle؛ سطح بایت‌کد Java/Kotlin برابر 17 |
| Android SDK | compile/target 36 | compile 37 برای افزونه‌های جدید؛ target فعلاً مطابق Flutter برابر 36 |
| Android NDK | پوشهٔ 28.2.13676358 با محتوای واقعی نسخهٔ 27 | نصب رسمی r28c / 28.2.13676358؛ compiler واقعی Clang 19.0.1 تأیید شد |

پکیج‌های مستقیم و ابزارهای Flutter به نسخه‌های پایدار قابل resolve ارتقا یافتند؛ اجرای `flutter pub upgrade` تعداد ۹۶ وابستگی مستقیم و غیرمستقیم را تغییر داد. Firebase Core 5، Messaging 17، اعلان محلی 22، File Picker 13، Record 7 و PIN Fields 10 از جمله ارتقاهای اصلی‌اند. فایل‌های قفل برای بازتولید نصب نگهداری می‌شوند.

فایل‌های `gradlew`، `gradlew.bat` و `gradle-wrapper.jar` از ignore خارج شدند تا wrapper تأییدشده نیز همراه پروژه قابل نگهداری باشد؛ در این مرحله چیزی stage یا commit نشده است.

آرشیو NDK از مخزن رسمی گوگل دریافت و SHA-1 آن با فرادادهٔ رسمی تطبیق داده شد: `086bba43ff2f5eb0e387b15c8278bb4e0d89ba1d`. محتوای اشتباه قبلی به `backend/.local/ndk-before-repair-28.2.13676358` منتقل شد و حذف نشد. نسخهٔ واقعی ابزار بررسی شد؛ فایل‌های metadata برای وانمودکردن نسخهٔ بالاتر تغییر نکردند. NDK نصب‌شده در SDK مشترک سیستم قرار دارد و پروژه‌های دیگری که همین نسخه را درخواست می‌کنند نیز از نصب معتبر استفاده خواهند کرد.

## محدودیت‌های عمدی و قابل پیگیری

- Flutter و Dart با هم نسخه‌بندی می‌شوند؛ Dart جداگانه جایگزین SDK همراه Flutter نشده است.
- Prisma 8 فعلاً `8.0.0-rc.30` است؛ نسخهٔ آزمایشی وارد پروژه نشده است.
- PostgreSQL نصب‌شده 18.6، طبق [جدول رسمی نسخه‌های پشتیبانی‌شده](https://www.postgresql.org/support/versioning/)، آخرین نسخهٔ پایدار فعلی است. PostgreSQL 19 هنوز RC است و وارد دیتابیس مشترک سیستم نشده است.
- TypeScript 7 پایدار است، اما peer dependency نسخهٔ فعلی `@nestjs/swagger` فقط TypeScript 5 یا 6 را می‌پذیرد؛ نسخهٔ 6.0.3 انتخاب شد.
- Chewie 1.17.4 وابسته به `cupertino_icons ^1.0.9` است؛ نسخهٔ 2 آیکون‌ها با این مجموعه resolve نمی‌شود.
- `flutter_html 3.0.0` از API داخلی `html` استفاده می‌کند که در `html 0.15.7` حذف شده است. تست کامپایل این ناسازگاری را آشکار کرد؛ `html` روی 0.15.6 تثبیت شده تا رندر مقالات سالم بماند.
- بررسی نهایی `flutter pub outdated --json` برای هیچ پکیجی نسخهٔ upgradable بالاتر نشان نداد. نسخه‌های جدیدتر `built_collection`، `cli_util`، `cross_file`، `material_color_utilities`، `objective_c` و `test_api` با محدودیت‌های SDK یا وابستگی‌های فعلی resolve نمی‌شوند؛ `html` استثنای تثبیت‌شدهٔ بالا است.
- نسخه‌های جدیدتر AGP/Gradle موجودند. بررسی خودکار ارتقای خارج از محدودهٔ پشتیبانی Flutter فعلی و حذف وابستگی‌های مستقیم Android را رد کرد. ترکیب انتخاب‌شده به سقف شناخته‌شدهٔ Flutter 3.47 برای پشتیبانی کامل Kotlin و Gradle محدود شد؛ این تصمیم به معنی جدیدترین شمارهٔ منتشرشده برای هر ابزار نیست.
- بیلد واقعی نشان داد `permission_handler_android` به API 37 نیاز دارد. SDK Manager پلتفرم را به‌صورت `android-37.0` نصب می‌کند؛ AGP 9.1.0 آن را resolve نکرد. طبق جدول رسمی گوگل، حداقل نسخه برای این SDK برابر 9.1.1 است؛ همین اصلاحیه انتخاب شد و فایل یا شمارهٔ نسخهٔ SDK دست‌کاری نشد.
- `android.builtInKotlin=false` و `android.newDsl=false` برای سازگاری افزونه‌های فعلی باقی مانده‌اند؛ مهاجرت کامل افزونه‌ها به Kotlin داخلی جداگانه است.
- بررسی خودکار خاموش‌کردن strict در TypeScript و فعال‌کردن اسکریپت‌های نصب را نیز رد کرد؛ هیچ‌کدام اعمال نشد. خطاهای catch با بررسی نوع و types مورد نیاز اصلاح شدند. npm ممکن است دربارهٔ install scripts مسدودشده هشدار دهد؛ مجوز دائمی به آن‌ها داده نشده است.

## تغییرات سازگاری

- Prisma 7 با درایور رسمی PostgreSQL اجرا می‌شود؛ URL دیتابیس در `prisma.config.ts` از محیط خوانده می‌شود. داده یا مدل دیتابیس برای این ارتقا reset نشده است.
- CommonJS برنامه حفظ شده؛ Node جدید امکان مصرف پکیج‌های ESM در Nest 12 را فراهم می‌کند.
- مسیر دانلود فایل به wildcard نام‌دار Express 5 منتقل شد؛ مجوز فایل خصوصی و لینک امضاشده دوباره تست می‌شود.
- انتخاب فایل به `FilePicker.pickFile` و خواندن bytes با API جدید منتقل شد.
- اعلان‌ها به پارامترهای نام‌دار نسخهٔ 22 منتقل شدند.
- ورودی OTP با API جدید PIN Fields پیاده‌سازی شد؛ کنترلر متن والد برای SMS autofill حفظ می‌شود و تست چرخهٔ عمر دارد.
- خطای واقعی کش افزایشی Kotlin با پیام `this and base files have different roots` رخ داد، چون Pub cache روی C و پروژه روی D است. `kotlin.incremental=false` برای این چیدمان تنظیم شد؛ Dart hot reload مستقل است. خروجی‌های تولیدشده با `flutter clean` پیش از بیلد نهایی پاک شدند.
- آسیب‌پذیری minimatch در ابزار Nest CLI با override محدود به همان CLI اصلاح شد؛ نسخه‌های runtime دست‌کاری نشدند.

## اجرای روزمره

IDE هنگام Run، Node محلی پروژه را خودکار انتخاب می‌کند. برای دیدن لاگ زندهٔ بک‌اند و OTP توسعه، از ریشهٔ پروژه اجرا کنید:

```powershell
.\scripts\start-local-backend.ps1
```

اگر بک‌اند خودکار روی پورت 3001 روشن است، ابتدا همان سرویس را با `scripts/stop-local-backend.ps1` متوقف کنید. این اسکریپت فقط پردازش احراز‌شدهٔ GymAI را متوقف می‌کند.

برای فرمان‌های دستی در یک ترمینال تازه:

```powershell
. .\scripts\use-local-node.ps1
cd backend
node --version
npm.cmd --version
npm.cmd ci
npm.cmd run prisma:generate
npm.cmd run build
npm.cmd test
```

Node محلی و کش دانلود در git ثبت نمی‌شوند. روی سیستم تازه، Node 26.13+ از شاخهٔ LTS و npm 12.2.1 را نصب کنید؛ `.node-version` و `.nvmrc` نسخهٔ هدف را مشخص می‌کنند. نسخهٔ سیستم خارج از این ترمینال ممکن است همچنان Node 24 باشد؛ نیونتا تحت تأثیر قرار نگرفته است.

## اعتبارسنجی

بررسی‌های تأییدشده:

- بیلد NestJS با Node 26 و Prisma 7 موفق است؛ ۱۵ تست واحد پاس شدند.
- هر شش تست یکپارچهٔ `test:local`، `test:integration`، `test:social`، `test:data`، `test:trainer-community` و `test:gamification` روی پایگاه محلی پاس شدند. اجرای نهایی پس از dotenv 18 نیز جداگانه در لاگ‌های `toolchain-final-*` ثبت می‌شود.
- ۲۳ تست منتخب Flutter شامل دو تست جدید OTP پاس شدند؛ ۷ تست تنظیمات محیط پس از انتقال به `dotenv.loadFromString` نیز پاس شدند.
- تحلیل کامل Dart صفر ERROR داشت؛ ۴۹ WARNING و ۵۴۴۸ INFO از lintهای پروژه باقی‌اند. بنابراین عبارت «تحلیل کاملاً پاک» درست نیست.
- بررسی `flutter analyze --suggestions --no-pub` ترکیب Java/Gradle/AGP/KGP را compatible اعلام کرد.
- کامپایل JavaScript وب موفق و `build/web` تولید شد. بررسی آزمایشی WebAssembly دربارهٔ `socket_io_common` و JS interop هشدار می‌دهد؛ خروجی Wasm تأیید نشده است. اجرای مرورگر در این مرحله بررسی نشد.
- ممیزی نهایی npm صفر آسیب‌پذیری گزارش کرد. bcrypt native با Node 26 هش و مقایسهٔ آزمایشی را با موفقیت انجام داد.
- PostgreSQL نصب‌شده نسخهٔ 18.6 است؛ اتصال، مدل‌ها و migration status سالم‌اند. برای این ارتقا هیچ migration جدیدی لازم نبود.

اجرای کامل نخست Flutter: ۵۱۹ تست موفق و ۱۲ مورد ناموفق. ناسازگاری تست تنظیمات با flutter_dotenv 6 رفع شد؛ ۱۱ شکست دیگر مستقل از ارتقای وابستگی‌ها هستند و هنوز رفع نشده‌اند:

| فایل تست | موارد ناموفق |
|---|---|
| `test/ai/coach/coach_brain_workout_generation_test.dart` | ۳ انتظار ساخت برنامه/پرسش تکمیلی؛ کد فعلی ساخت برنامه در چت را به مسیر اختصاصی هدایت می‌کند |
| `test/ai/knowledge/runtime/coach_knowledge_runtime_test.dart` | ۴ انتظار رتبه‌بندی دانش/توضیح entity |
| `test/ai/integration/memory_context_integration_test.dart` | ۱ مورد مقداردهی binding هنگام خواندن حافظه |
| `test/features/coach_chat/coach_chat_completion_service_test.dart` | ۱ انتظار پاسخ مسیر OpenAI در برابر خروجی spy |
| `test/features/coach/coach_home_screen_test.dart` | ۱ انتظار UI هاب مربی |
| `test/features/workout_program_request/ai_to_stored_workout_program_mapper_test.dart` | ۱ انتظار نگاشت برنامه به جلسات |

برای جلوگیری از نسبت‌دادن نادرست این شکست‌ها به ارتقا، همین شش فایل در `backend/.local/toolchain-baseline-project` با pubspec و lock پیش از ارتقا اجرا شدند: ۲۴ موفق و **همان ۱۱ شکست**. منطق AI در کپی و پروژهٔ اصلی یکسان بود؛ فقط فایل‌های UI وابسته به APIهای قدیمی از index پیش از تغییر برای سازگاری با پکیج‌های قدیمی استفاده شدند. کپی موقت، index، فایل‌های اصلی و داده‌های واقعی را تغییر نداد. تست ناموفق پنهان، حذف یا skip نشده است.

اجرای کامل نهایی Flutter بعد از اصلاح dotenv: **۵۲۶ موفق، همان ۱۱ ناموفق**. این مرحله ابزارها و وابستگی‌ها را ارتقا می‌دهد؛ این ۱۱ مسئله برای مرحلهٔ اصلاح قابلیت‌ها باز هستند.

بیلد نهایی Android با NDK رسمی، پس از `flutter clean`، موفق شد: ۱۱۲۱ ورودی task و خروج Flutter با کد صفر. APK مربوط به debug / android-x64 است؛ نصب با `adb install -r` موفق شد و داده‌های اپ پاک نشدند. بررسی zipalign با صفحهٔ ۱۶ کیلوبایتی نیز کد صفر داد. در لاگ نمونهٔ همان اجرا خطاهای JNI، MissingPlugin، Unhandled Exception یا FATAL EXCEPTION دیده نشد؛ تصویر ثبت‌شده در آن لحظه هنوز صفحهٔ آغازین بود. نشست attach عامل به تأیید نهایی hot reload نرسید.

کاربر سپس موفقیت اجرای اپ را تأیید کرد و صریحاً خواست چون در IDE دیگری در حال اجراست، اجرای دیگری انجام نشود. تا درخواست تازهٔ او، build، run، attach، نصب مجدد یا restart سرویس برای بررسی اجرا انجام نشود. ادامهٔ موردنظر پس از ارتقا، تکمیل مهاجرت قابلیت‌های باقی‌مانده، به‌ویژه مالی و اشتراک، است.

**یادداشت بعدی:** کاربر سپس پایان کار IDE دیگر و در اختیار بودن امولاتور را اعلام کرد؛ محدودیت اجرای بالا لغو شد. مهاجرت مالی و ادمین ادامه یافت، شکست‌های قبلی تست اصلاح شدند و نتیجهٔ جدید در [LOCAL_MIGRATION_STATUS.md](LOCAL_MIGRATION_STATUS.md) و [FINANCE_MIGRATION_WORKLOG.md](FINANCE_MIGRATION_WORKLOG.md) آمده است. شمارش ۱۱ شکست بالا مربوط به مرحلهٔ ارتقا است.

لاگ‌های این مرحله در `backend/.local/toolchain-*` هستند؛ ممکن است داده‌های نشست یا توسعه در بعضی لاگ‌ها باشد و نباید عمومی شوند. خروجی release / ARM و اجرای سایر سیستم‌عامل‌ها در این مرحله تأیید نشده‌اند.

## منابع رسمی

- [Flutter SDK archive](https://docs.flutter.dev/install/archive)
- [Flutter و مهاجرت Kotlin داخلی](https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin)
- [راهنمای مهاجرت NestJS 12](https://docs.nestjs.com/migration-guide)
- [راهنمای مهاجرت Prisma 7](https://www.prisma.io/docs/guides/upgrade-prisma-orm/v7)
- [نسخه‌ها و سازگاری Android Gradle Plugin](https://developer.android.com/build/releases/about-agp)
