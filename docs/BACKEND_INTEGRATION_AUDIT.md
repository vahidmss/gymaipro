# بررسی اتصال قابلیت‌های GymAI به NestJS

تاریخ مرجع: ۲۰۲۶-۱۱-۰۳. پروژه: `D:\gymaipro`.

> وضعیت فعلی و تست‌های مراحل اتصال در [LOCAL_MIGRATION_STATUS.md](LOCAL_MIGRATION_STATUS.md) ثبت شده است.
> این سند شواهد بررسی اولیه قبل از اصلاح‌ها را نگه می‌دارد؛ شمارش‌ها و کمبودهای زیر وضعیت امروز نیستند.

## نتیجه

مهاجرت فرانت‌اند از قراردادهای Supabase/SQL/Edge Functions به NestJS کامل نشده است.
اتصال لوکال، ورود و چند مسیر ذخیره‌سازی برقرارند، ولی بخش بزرگی از UI هنوز
نام جدول‌ها، viewها، RPCها، قالب JSON و رویدادهای قدیمی را انتظار دارد.
پاسخ سالم health و موفقیت تست‌های مسیرهای اصلی، پوشش همه قابلیت‌های محصول را اثبات نمی‌کنند.

این گزارش از اسکن ۱۱۶۳ فایل Dart، routeهای Swagger سرور زنده، خواندن کد
سرویس‌های حساس، شمارش فقط‌خواندنی دیتابیس `GymAI`، بررسی فایل‌های seed و
لاگ پیوست کاربر تهیه شده است. در این بررسی داده‌ای ایجاد، حذف یا seed نشده است.

| شاخص | نتیجه |
|---|---:|
| عملیات HTTP اعلام‌شده در Swagger زنده | ۷۵ |
| نام منبع داده در فراخوانی‌های `.from(...)` فرانت‌اند | ۷۷ |
| محل فراخوانی این منابع در کد | ۷۳۸ |
| منابعی که هیچ روش HTTP متناظری ندارند | ۶۴ |
| محل‌های فراخوانی فاقد روش و مسیر متناظر | ۵۲۵ |
| نام RPC شناسایی‌شده / routeهای RPC سرور | ۲۳ / صفر |
| نام تابع قدیمی شناسایی‌شده / routeهای functions سرور | ۵ / صفر |
| ترکیب روش و مسیر خطادار متمایز در لاگ پیوست | ۱۲، همگی ۴۰۴ |

این اعداد **موجودی قرارداد و مسیر** هستند، نه درصد موفقیت همه صفحات. وجود
route به‌تنهایی به معنی صحت فیلتر، مجوز، مدل پاسخ، رابطه‌ها یا اثر تجاری نیست.
آمار از نام‌های literal و متغیرهای محلی قابل حل استخراج شده؛ فراخوانی‌های
کاملاً پویا و وابستگی‌های خارجی ممکن است بررسی تکمیلی بخواهند. همه صفحات
با کلیک دستی و همه سناریوهای دوکاربره در این ممیزی اجرا نشده‌اند.
وضعیت کلیدهای سرویس‌های خارجی فقط از فایل `backend/.env` خوانده شده؛
اعتبار آن‌ها و متغیرهای محیطی فرآیند زنده جداگانه آزمایش نشده‌اند.

## چهار مورد گزارش‌شده توسط کاربر

### ۱. چت همگانی — پیاده‌سازی متناظر وجود ندارد

- `PublicChatService` پیام‌ها را از `public_chat_with_senders` می‌خواند و در
  `public_chat_messages` می‌نویسد؛ هر دو مسیر روی API زنده ۴۰۴ می‌دهند.
- مدل `ChatConversation` مقدار `PUBLIC` دارد، اما صرف داشتن enum، کانال و
  عملیات عمومی را نمی‌سازد. در دیتابیس، تعداد گفتگوی PUBLIC نیز صفر است.
- فرانت‌اند رویداد `public_chat_messages:insert/update` می‌خواهد؛ gateway
  فعلی `new_message`، `presence_update` و `user_typing` منتشر می‌کند.
- حذف و مسدودسازی چت عمومی، نام و تصویر فرستنده و شمارنده‌ها نیز باید در
  قرارداد جدید پیاده‌سازی شوند.

شواهد: [public_chat_service.dart:21](../lib/chat/services/public_chat_service.dart)،
[chat.gateway.ts](../backend/src/modules/chat/chat.gateway.ts)،
[chat.controller.ts](../backend/src/modules/chat/chat.controller.ts).

### ۲. دوستان — مدل دیتابیس هست، API و قرارداد فرانت‌اند آماده نیست

- کلاینت از `friendship_requests`، `friendship_requests_with_users`،
  `user_friends`، `user_friends_with_info` و `user_blocks` استفاده می‌کند.
- این منابع route ندارند. RPCهای `get_suggested_users` و
  `remove_friend_bidirectional` هم پیاده‌سازی نشده‌اند.
- بک‌اند مدل `Friendship` با `requesterId/addresseeId/status` دارد ولی ماژول
  دوستی در `AppModule` ثبت نشده است. طراحی یک مدل مشترک جایگزین، نیاز به
  API درخواست/قبول/رد/لغو/حذف/بلاک و DTO مناسب دارد.
- جستجو و اطلاعات افراد به خواندن پروفایل دیگران وابسته است؛ مسیر فعلی
  `/client/profiles` تنها پروفایل کاربر جاری را برمی‌گرداند.
- در دیتابیس فعلی فقط یک حساب کاربری وجود دارد و رکورد دوستی صفر است؛
  داده دوستان قبلی در این دیتابیس مشاهده نشد.

شواهد: [friendship_service.dart](../lib/my_club/services/friendship_service.dart)،
[user_profile_service.dart](../lib/user_profile/services/user_profile_service.dart)،
[app.module.ts](../backend/src/app.module.ts)،
[schema.prisma](../backend/prisma/schema.prisma).

### ۳. حساب مربی هوش مصنوعی — شناسه در کد هست، رکورد محلی موجود نیست

- شناسه پیش‌فرض هنوز `ddb977b5-0d39-4d9f-9a11-8dabbf301c02` است؛ در
  دیتابیس فعلی حساب متناظر، `TrainerDetail` و پروفایل سیستمی یافت نشد.
- کلاینت `gymai_trainer` را جستجو می‌کند؛ seed، نام `gymai_coach` می‌سازد.
- fallback ساخت کلاینت، شناسه دیگری یعنی
  `00000000-0000-0000-0000-000000000001` دارد و تلاش می‌کند `POST profiles`
  انجام دهد؛ این route وجود ندارد و ساخت حساب سیستمی هم باید سروری باشد.
- حتی با ساخت رکورد، مسیر پروفایل فعلی اطلاعات کاربر دیگری را برنمی‌گرداند؛
  بنابراین اجرای seed به‌تنهایی مشکل را حل نمی‌کند.
- یک شناسه canonical برای User و DTO پروفایل، نام canonical و endpoint
  خواندن امن پروفایل عمومی/سیستمی لازم است. حساب AI با تنظیم کلید LLM دو
  موضوع جدا هستند.

شواهد: [app_config.dart](../lib/config/app_config.dart)،
[ai_trainer_service.dart:10](../lib/services/ai_trainer_service.dart)،
[seed.ts:11](../backend/prisma/seed.ts)،
[client.service.ts:51](../backend/src/modules/client/client.service.ts).

### ۴. برنامه مبتدی — کد برنامه باقی است، وابستگی‌های اجرای آن ناقص‌اند

زنجیره فعلی `BeginnerStarterProgramService` این مانع‌ها را دارد:

1. `ExerciseService` مسیر `ai_exercises` را می‌خواند که ۴۰۴ است؛ endpoint
   جدید `/workouts/exercises` در این سرویس استفاده نشده است.
2. جدول `exercises` نیز خالی است؛ تغییر مسیر بدون انتقال محتوا کافی نیست.
3. فایل `v36_data.json` فقط **۲۰ item از total=114** دارد. seed موجود همان
   ۲۰ item را می‌خواند؛ کل کاتالوگ با اجرای آن وارد نمی‌شود. پوشش اسلات‌های
   لازم برای سه جلسه برنامه باید با کاتالوگ واقعی آزموده شود.
4. حساب مربی AI و مسیرهای `trainer_clients` برای ثبت شاگردی موجود نیستند.
5. `ActiveProgramService` فیلدهای `active_program_id` و
   `active_session_date` را PATCH می‌کند، اما whitelist پروفایل آن‌ها را
   نمی‌پذیرد. درخواست می‌تواند پاسخ موفق بدهد و فعال‌سازی ذخیره نشود.
6. مسیر سازگاری برنامه‌ها `trainer_id` ورودی را به رابطه واقعی برنامه خودِ
   ورزشکار تبدیل نمی‌کند؛ `trainerId` در این حالت null ساخته می‌شود.

هیچ `WorkoutProgram` هم اکنون در دیتابیس وجود ندارد. منطق برنامه مبتدی
نسخه ۷ در کد موجود است؛ داده برنامه‌های قبلی در این دیتابیس وارد نشده است.

شواهد: [beginner_starter_program_service.dart:130](../lib/workout_log/services/beginner_starter_program_service.dart)،
[exercise_service.dart:317](../lib/services/exercise_service.dart)،
[active_program_service.dart:28](../lib/services/active_program_service.dart)،
[client.service.ts:10](../backend/src/modules/client/client.service.ts)،
[client.service.ts:224](../backend/src/modules/client/client.service.ts).

## وضعیت سایر بخش‌ها

| بخش | وضعیت و مانع اصلی |
|---|---|
| ورود و ثبت‌نام | مسیرهای اصلی متصل؛ منطق نشست و refresh کلاینت ناقص است |
| پروفایل خود کاربر | خواندن و ویرایش پایه متصل؛ همه فیلدهای محصول پشتیبانی نمی‌شوند |
| پروفایل دیگران، جستجو، مربیان | کلاینت از profiles قدیمی استفاده می‌کند؛ scope مسیر جدید فقط خود کاربر است؛ `users/search` جایگزینِ استفاده‌شده در UI نیست |
| چت خصوصی | GET لیست گفتگو هست؛ ساخت/تغییر گفتگو و قالب ذخیره پیام‌ها با کلاینت متفاوت است |
| وضعیت آنلاین و تایپ | `chat_presence` فاقد route؛ قرارداد realtime با gateway هم‌خوان نیست |
| برنامه تمرین و غذا | CRUD سند JSON موجود است؛ فعال‌سازی، ارسال مربی، انقضا و منطق تجاری کامل نیست |
| لاگ روزانه تمرین و غذا | ذخیره سند متصل است؛ لاگ‌های normalized و محاسبات سرور از آن تغذیه نمی‌شوند |
| آمار، نقشه عضلات و استمرار | سرور `WorkoutLog/MealLog` را می‌خواند؛ UI سندهای روزانه را ذخیره می‌کند؛ دو مسیر داده به هم متصل نشده‌اند |
| مربی AI و تولید برنامه | حساب سیستمی غایب؛ کاتالوگ خالی؛ حافظه و تاریخچه coach فاقد route؛ رابط LLM قدیمی متصل نیست |
| وزن هفتگی و تحلیل پیشرفت | `weekly_weight_records` و `progress_analyses` فاقد route؛ PhysicalMetric سرور قرارداد دیگری دارد |
| اعلان‌ها | GET موجود، ولی `body/isRead/createdAt` با `message/is_read/created_at` مدل UI متفاوت است؛ RPCها و functions اعلان غایب‌اند |
| Firebase و تنظیمات اعلان | `device_tokens` و `user_notification_settings` فاقد route؛ flag خاموشی لوکال همه راه‌اندازی‌های Firebase را متوقف نکرده و در اجرای Android تلاش FCM مشاهده شد |
| اشتراک، خرید برنامه و کیف پول | خواندن کیف پول هست؛ بیشتر منابع مالی قدیمی فاقد route؛ fulfillment سفارش‌های غیرشارژ کامل نیست |
| تسویه مربی، کمیسیون و تخفیف | payout/escrow/discount/commission/platform revenue قرارداد اجرایی متناظر ندارند |
| رتبه‌بندی و دستاورد | `user_rankings` و RPCهای موردنیاز وجود ندارند؛ جدول achievements خالی است |
| کانال مربیان و محتوای اختصاصی | trainer_channels/posts و RPC حذف پست غایب‌اند |
| علاقه‌مندی، لایک، نظر، موسیقی | منابع user_*_likes/favorites، comments، custom_music و بعضی RPCها فاقد route هستند |
| اطلاعات محرمانه و تصاویر | confidential_user_info غایب؛ کنترل دسترسی خصوصی فایل و signed URL واقعی موجود نیست |
| پنل ادمین | چند endpoint جدید دارد؛ UI قدیمی هنوز بسیاری از جدول‌ها، viewها و RPCهای قبلی را فراخوانی می‌کند |
| کنترل نسخه، نگهداری، اعلان عمومی و crash report | app_runtime_controls، announcements، audit و گزارش خطا فاقد route مورد انتظار UI هستند |

## یافته‌های مهمی که با اضافه‌کردن route به‌تنهایی حل نمی‌شوند

### F01 — P0: کنترل عضویت در چت خصوصی ناقص است

`ChatController.getMessages` شناسه کاربر را به سرویس نمی‌دهد؛
`ChatService.getMessages` فقط بر اساس conversationId جستجو می‌کند. عضویت
کاربر در `join_room`، `join_channel`، `send_message` و markAsRead هم به‌درستی
بررسی نمی‌شود. JWT معتبر به‌تنهایی مجوز دیدن یا نوشتن هر گفتگو نیست.
در gateway نیز وضعیت ban/isActive کاربر از دیتابیس بررسی نمی‌شود.

این یافته از خواندن کد است؛ برای اثبات آن هیچ پیام یا اطلاعات کاربر دیگری
در این ممیزی خوانده یا ارسال نشده است. اصلاح باید با تست دو حساب و رد
خواندن/عضویت/ارسال در گفتگوی غیرمجاز همراه باشد.

شواهد: [chat.controller.ts:32](../backend/src/modules/chat/chat.controller.ts)،
[chat.service.ts:96](../backend/src/modules/chat/chat.service.ts)،
[chat.gateway.ts:73](../backend/src/modules/chat/chat.gateway.ts).

### F02 — P0: ساخت برنامه برای ورزشکار دیگر در API normalized مجوز کافی ندارد

`WorkoutsService.createWorkoutProgram` و `NutritionService.createMealPlan`
مقدار athleteId ورودی را می‌پذیرند و برنامه‌های فعال قبلی او را غیرفعال
می‌کنند؛ مجوز مربی و رابطه تاییدشده قبل از این تغییر بررسی نشده است.
وجود چنین بررسی‌ای در `/client/*` مسیرهای دیگر را ایمن نمی‌کند.

شواهد: [workouts.service.ts:95](../backend/src/modules/workouts/workouts.service.ts)،
[nutrition.service.ts](../backend/src/modules/nutrition/nutrition.service.ts).

### F03 — P0: عملیات مالی هنوز برای تراکنش واقعی قابل اتکا نیست

- `debitBalance` کافی‌بودن موجودی را بیرون transaction می‌سنجد؛ دو برداشت
  هم‌زمان می‌توانند هر دو از همان موجودی قبلی عبور کنند.
- callback پرداخت قبل از fulfillment، session را SUCCESS می‌کند. خطای
  fulfillment می‌تواند پرداخت موفقِ بدون تحویل بسازد؛ callbackهای هم‌زمان
  هم قفل/CAS یا ledger یکتای اعمال پرداخت ندارند. `trackingCode` یکتا نیست.
- مبلغ درخواست از کلاینت گرفته می‌شود و قیمت معتبر محصول در سرور محاسبه
  نمی‌شود. orderType نیز فقط string است و enum نمایشی Swagger اعتبارسنجی نیست.
- fulfillment فعلی برای شارژ کیف پول عمل دارد و در پایان امتیاز می‌دهد؛
  ساخت اشتراک/VIP، خرید برنامه مربی و سفارش AI در آن پیاده‌سازی نشده‌اند.

این سناریوها از کد بررسی شدند؛ هیچ پرداخت، برداشت یا تماس واقعی با درگاه
در این ممیزی انجام نشده است. فعلاً روشن‌کردن UI پرداخت راه‌حل این بخش نیست.

شواهد: [wallet.service.ts:112](../backend/src/modules/wallet/wallet.service.ts)،
[payments.service.ts:128](../backend/src/modules/payments/payments.service.ts)،
[payments.service.ts:203](../backend/src/modules/payments/payments.service.ts)،
[payments.dto.ts](../backend/src/modules/payments/dto/payments.dto.ts).

### F04 — P0/P1: فایل خصوصی و محدوده مسیر ذخیره‌سازی تعریف نشده است

`createSignedUrl` در کلاینت صرفاً URL عمومی برمی‌گرداند. سرور uploads را
static و بدون سیاست مالکیت فایل منتشر می‌کند. category/bucket ورودی پیش
از `path.join` به محدوده uploads مقید نشده است. همچنین FileInterceptor
فعلی محدودیت حجمِ اعلام‌شده در env را اعمال نمی‌کند.

از وجود این کد، وقوع افشای اطلاعات را نتیجه نمی‌گیریم؛ دسترسی یا بارگذاری
آزمایشی اطلاعات محرمانه انجام نشده است. اما قرارداد فعلی تضمین خصوصی‌بودن
عکس محرمانه و رسانه خصوصی را فراهم نمی‌کند.

شواهد: [storage.service.ts:35](../backend/src/modules/storage/storage.service.ts)،
[storage.controller.ts:36](../backend/src/modules/storage/storage.controller.ts)،
[main.ts:57](../backend/src/main.ts)،
[app_api_bridge.dart:805](../lib/core/app_api_bridge.dart).

### F05 — P1: چت خصوصی حتی با GET موفق، قرارداد مناسبی ندارد

کلاینت JSONB قدیمیِ `chat_conversations.messages` و فیلدهای
`user1_id/user2_id` را می‌خواهد و پیام را با PATCH گفتگو اضافه می‌کند.
سرور `participant1Id/participant2Id`، جدول `ChatMessage` و ارسال Socket دارد.
queryهای `_or` قدیمی در کنترلر لیست گفتگو هم parse نمی‌شوند. بنابراین GET
۲۰۰ِ لیست گفتگو، صحت ارسال و نمایش پیام را اثبات نمی‌کند.

شواهد: [chat_service.dart:12](../lib/chat/services/chat_service.dart)،
[user_chat_message.dart:130](../lib/chat/models/user_chat_message.dart)،
[chat.service.ts](../backend/src/modules/chat/chat.service.ts).

### F06 — P1: لایه سازگاری، PostgREST و realtime واقعی نیست

- `onPostgresChanges` رویدادهای `table:insert/update/delete/all` می‌سازد؛
  چنین رویدادهایی توسط gateway فعلی منتشر نمی‌شوند.
- `.stream()` فقط یک Future خواندن می‌سازد. فیلترهای chain بعدی هم پس از
  آغاز execute اضافه می‌شوند؛ stream پایدار و فیلتر realtime نیست.
- `.count()` طول صفحه دریافت‌شده را می‌شمارد و total واقعی سرور را نمی‌دهد.
- `containedBy` هیچ کاری نمی‌کند؛ select ستون‌ها و joinها به قرارداد سرور
  تبدیل نمی‌شود؛ بیشتر فیلترهای SQL-like در کنترلرها پشتیبانی نمی‌شوند.
- RPC در خطا می‌تواند مقدار پیش‌فرض صفر/false/خالی بدهد و خرابی را شبیه
  «داده‌ای وجود ندارد» نشان دهد. شکست upload هم URL ساختگی برمی‌گرداند.

شواهد: [app_api_bridge.dart:41](../lib/core/app_api_bridge.dart)،
[app_api_bridge.dart:448](../lib/core/app_api_bridge.dart)،
[app_api_bridge.dart:549](../lib/core/app_api_bridge.dart)،
[app_api_bridge.dart:904](../lib/core/app_api_bridge.dart).

### F07 — P1: نشست و refresh کلاینت ناقص است

`BackendSession.isExpired` همیشه false است؛ currentSession مقدار refreshToken
را بازسازی نمی‌کند و start/stopAutoRefresh خالی‌اند. توکن خراب هم می‌تواند
به کاربر ساختگی `default_user` تبدیل شود. interceptor در retry پس از ۴۰۱
علامت «قبلاً refresh شد» ندارد و درخواست‌های هم‌زمان refresh را هم هماهنگ
نمی‌کند. در سرور، محدودیت تعداد تلاش ناموفق OTP و ابطال/گردش refresh token
نیز وجود ندارد؛ secretهای fallback ثابت باید از پیکربندی عملیاتی حذف شوند.

شواهد: [app_api_bridge.dart:87](../lib/core/app_api_bridge.dart)،
[app_api_bridge.dart:198](../lib/core/app_api_bridge.dart)،
[app_api_bridge.dart:268](../lib/core/app_api_bridge.dart)،
[api_client.dart:76](../lib/core/api_client.dart)،
[auth.service.ts](../backend/src/modules/auth/auth.service.ts).

### F08 — P1: مدل‌های موازی، آمار و فعال‌سازی را از ذخیره داده جدا کرده‌اند

UI به `/client/workout-daily-logs` و `/client/food-logs` سند JSON می‌فرستد.
سرویس‌های آمار، استمرار، heatmap و هدف تغذیه از `WorkoutLog/MealLog` و
رابطه‌های normalized استفاده می‌کنند. مسیر ذخیره سند روزانه آن‌ها را
به‌روز نمی‌کند. بنابراین تست «ذخیره و خواندن سند» برای تایید امتیاز،
heatmap، نمودار و استمرار کافی نیست.

همین شکاف در برنامه‌ها هم وجود دارد: سند clientDocument ذخیره می‌شود ولی
همه روزها/حرکات و قواعد ارسال/فعال/انقضا در مدل normalized ایجاد نمی‌شوند.

شواهد: [client.service.ts:161](../backend/src/modules/client/client.service.ts)،
[client.service.ts:224](../backend/src/modules/client/client.service.ts)،
[workouts.service.ts:183](../backend/src/modules/workouts/workouts.service.ts)،
[nutrition.service.ts](../backend/src/modules/nutrition/nutrition.service.ts).

### F09 — P1: فعال‌سازی و بعضی تغییرات پروفایل با پاسخ موفق نادیده گرفته می‌شوند

whitelist فعلی active_program_id، active_session_date و بسیاری از فیلدهای
پروفایل محصول را ذخیره نمی‌کند، ولی body ناشناخته رد نمی‌شود و پاسخ یک
پروفایل معتبر برمی‌گردد. فیلترهایی مثل role یا ilike هم در خواندن پروفایل
اعمال نمی‌شوند. این می‌تواند جستجو/فهرست مربیان را خالی یا اشتباه نشان دهد.
به API عمومیِ حداقلی برای دیگران و API خصوصیِ کامل برای خود کاربر نیاز است؛
عمومی‌کردن بی‌قید همه فیلدهای پروفایل راه‌حل مناسبی نیست.

شواهد: [client.service.ts:10](../backend/src/modules/client/client.service.ts)،
[client.service.ts:51](../backend/src/modules/client/client.service.ts)،
[active_program_service.dart](../lib/services/active_program_service.dart).

### F10 — P1: AI، اعلان و فایل، ناسازگاری شکل پاسخ دارند

- `/functions/openai-chat` غایب است. API جدید `/ai/chat` پیام تکی و پاسخ
  `{message,sender}` دارد؛ جایگزین مستقیم قرارداد Chat Completions نیست.
- کلید OpenAI در env بک‌اند خالی است؛ AiService در این حالت پاسخ fallback
  می‌دهد. `generateWorkoutPlan` فعلی متن description می‌دهد، نه برنامه
  ساختاریافته با جلسات مورد انتظار pipeline کلاینت.
- حافظه، خلاصه، state و پیام‌های coach چهار قرارداد persistence غایب دارند.
- اعلان سرور `body/isRead/createdAt` دارد و NotificationItem کلاینت
  `message/is_read/created_at` می‌خواند؛ با اولین داده واقعی parsing می‌تواند
  خراب شود. PATCHهای جدید read/read-all هم جای RPCهای قدیمی استفاده نشده‌اند.
- URL سرور فایل `/uploads/...` است؛ bridge مسیر `/api/storage/bucket/...`
  می‌سازد. POST حذف فایل نیز route ندارد و خطایش در کلاینت پنهان می‌شود.

شواهد: [ai.service.ts](../backend/src/modules/ai/ai.service.ts)،
[coach_chat_remote_store.dart](../lib/ai/persistence/coach_chat_remote_store.dart)،
[notification_model.dart:41](../lib/notification/models/notification_model.dart)،
[notifications.service.ts](../backend/src/modules/notifications/notifications.service.ts)،
[app_api_bridge.dart:805](../lib/core/app_api_bridge.dart).

### F11 — P1: داده اولیه و داده قبلی دو کار جدا هستند

در دیتابیس تازه فقط یک User/Profile/Wallet وجود دارد. حساب AI، حرکت، غذا،
برنامه، دستاورد، رابطه مربی و گفتگوها صفرند. حساب‌ها و تاریخچه قدیمی در این
دیتابیس وارد نشده‌اند؛ درباره حذف یا سلامت منبع قبلی بدون دسترسی به آن
نمی‌توان نتیجه داد.

seed فعلی را نباید به‌عنوان راه‌حل کامل اجرا کرد: علاوه بر ناسازگاری نام AI،
ادمین و موجودی نمایشی می‌سازد و آمار نمایشی مربی هم دارد. فایل تمرین فقط
صفحه‌ای با ۲۰ item است؛ metadata تمرین ۱۰ مدخل و فایل غذای محلی ۱۵۰ غذا دارد.
به seed حداقلی و تکرارپذیر سیستم، انتقال کاتالوگ کامل و در صورت نیاز
migration جداگانه داده قدیمی نیاز است.

شواهد: [seed.ts:11](../backend/prisma/seed.ts)،
[seed.ts:50](../backend/prisma/seed.ts)،
[seed.ts:134](../backend/prisma/seed.ts)، `v36_data.json` و فایل‌های bulk_meta.

## ترتیب اصلاح پیشنهادی و معیار اتمام

1. **قرارداد و امنیت:** شناسه canonical User/Profile، DTOهای روشن، کنترل
   مالکیت چت/برنامه/فایل و ایمنی تراکنش مالی؛ فیلد ناشناخته بی‌صدا موفق نشود.
2. **بازگشت تجربه پایه:** پروفایل عمومی امن، حساب AI صحیح، کاتالوگ کامل
   تمرین/غذا، برنامه مبتدی و ذخیره برنامه فعال. معیار: نصب و فعال‌سازی برنامه
   روی حساب تازه، بستن و بازکردن اپ و مشاهده همان برنامه.
3. **اجتماعی و realtime:** دوستی و بلاک، چت عمومی و خصوصی، presence و read/typing
   با قرارداد واحد. معیار: دو حساب واقعی تستی؛ ارسال و دریافت بدون refresh،
   و رد دسترسی حساب سوم به گفتگوی خصوصی.
4. **تکمیل دامنه‌ها:** coach persistence و مدل AI، اعلان، محتوا، رتبه‌بندی،
   وزن و تحلیل، کانال‌ها و پنل ادمین؛ داده سند روزانه و محاسبات هم‌منبع شوند.
5. **مالی:** قیمت‌گذاری و تحویل سروری، ثبت یکتای اعمال پرداخت، برداشت شرطی،
   تسویه و کمیسیون؛ سپس تست sandbox درگاه و سناریوی callback تکراری/هم‌زمان.

برای جایگزینی `exec_sql` نباید یک endpoint اجرای آزاد SQL از موبایل ساخت.
DDL و seed باید در migration/ابزار سرور بمانند و هر قابلیت API محدود خودش
را داشته باشد. معیار نهایی، سناریوی واقعی قابلیت و مجوزهایش است؛ موفقیت
build، health یا CRUD به‌تنهایی معیار تکمیل مهاجرت نیست.

## بازتولید موجودی

```powershell
cd D:\gymaipro
node tool/audit_backend_integration.cjs
```

این ابزار فقط به API و دیتابیس loopback با نام دقیق GymAI دسترسی خواندنی
می‌زند. خروجی خام در `backend/.local/integration-audit/inventory.json` و
ماتریس در همان پوشه ساخته می‌شود. برای تحلیل لاگ، مسیر فایل لاگ را به‌عنوان
آرگومان بعدی بدهید. شمارش زیر snapshot این ممیزی است و خودکار زنده نمی‌شود.

## پیوست‌های موجودی و شواهد خواندنی

### A. کنترل فقط‌خواندنی API زنده

| روش | مسیر | پاسخ بدون توکن |
|---|---|---:|
| GET | `/api/health` | 200 |
| GET | `/api/public_chat_with_senders` | 404 |
| GET | `/api/public_chat_messages` | 404 |
| GET | `/api/friendship_requests` | 404 |
| GET | `/api/user_friends` | 404 |
| GET | `/api/ai_exercises` | 404 |
| GET | `/api/workouts/exercises` | 200 |
| GET | `/api/nutrition/foods` | 200 |
| GET | `/api/chat/conversations` | 401 |
| GET | `/api/coach_memories` | 404 |
| GET | `/api/subscriptions` | 404 |
| GET | `/api/app_runtime_controls` | 404 |

پاسخ ۴۰۱ چت در این جدول طبیعی است چون درخواست بدون توکن بوده؛ وجود مسیر و guard را نشان می‌دهد. پاسخ ۲۰۰ دو کاتالوگ به معنی پر بودن آن‌ها نیست؛ شمارش دیتابیس صفر است.

### B. شمارش مدل‌ها در دیتابیس محلی

| مدل | جدول | تعداد رکورد |
|---|---|---:|
| User | `users` | 1 |
| Profile | `profiles` | 1 |
| OtpCode | `otp_codes` | 2 |
| PhysicalMetric | `physical_metrics` | 0 |
| Exercise | `exercises` | 0 |
| WorkoutProgram | `workout_programs` | 0 |
| WorkoutProgramDay | `workout_program_days` | 0 |
| WorkoutProgramExercise | `workout_program_exercises` | 0 |
| WorkoutLog | `workout_logs` | 0 |
| WorkoutLogItem | `workout_log_items` | 0 |
| WorkoutDailyLog | `workout_daily_logs` | 0 |
| FoodDailyLog | `food_logs` | 0 |
| Food | `foods` | 0 |
| MealPlan | `meal_plans` | 0 |
| MealPlanDay | `meal_plan_days` | 0 |
| MealPlanItem | `meal_plan_items` | 0 |
| MealLog | `meal_logs` | 0 |
| TrainerDetail | `trainer_details` | 0 |
| TrainerCertificate | `trainer_certificates` | 0 |
| TrainerClientRelation | `trainer_client_relations` | 0 |
| TrainerReview | `trainer_reviews` | 0 |
| ChatConversation | `chat_conversations` | 0 |
| ChatMessage | `chat_messages` | 0 |
| Wallet | `wallets` | 1 |
| WalletTransaction | `wallet_transactions` | 0 |
| PaymentSession | `payment_sessions` | 0 |
| Friendship | `friendships` | 0 |
| Achievement | `achievements` | 0 |
| UserAchievement | `user_achievements` | 0 |
| Notification | `notifications` | 0 |
| AiChatLog | `ai_chat_logs` | 0 |

حساب سیستمی AI یافت شد: **خیر**. گفتگوی PUBLIC: **0**.

### C. روش‌های مورد انتظار برای همه منابع داده شناسایی‌شده

ستون «روش دارای route» فقط تطابق ساختاری مسیر و روش را نشان می‌دهد. صحت قرارداد و مجوزها در متن گزارش ارزیابی شده است. مسیرهای پارامتری مثل `/trainers/{id}` به‌اشتباه معادل collection فرض نشده‌اند.

| منبع داده در Flutter | مسیر مقصد | روش‌های موردنیاز | روش دارای route | روش فاقد route | تعداد محل استفاده |
|---|---|---|---|---|---|
| `achievements` | `/api/gamification/achievements` | GET, PATCH, POST | GET | PATCH, POST | 9 |
| `admin_wallet_actions` | `/api/admin_wallet_actions` | POST, GET | — | POST, GET | 5 |
| `ai_coach_plan_prices` | `/api/ai_coach_plan_prices` | GET, PATCH, POST | — | GET, PATCH, POST | 4 |
| `ai_exercises` | `/api/ai_exercises` | POST, GET, DELETE | — | POST, GET, DELETE | 10 |
| `app_runtime_controls` | `/api/app_runtime_controls` | GET, POST | — | GET, POST | 2 |
| `app_runtime_controls_audit` | `/api/app_runtime_controls_audit` | GET, POST | — | GET, POST | 2 |
| `article_reads` | `/api/article_reads` | GET | — | GET | 1 |
| `certificate_statistics` | `/api/certificate_statistics` | GET | — | GET | 1 |
| `certificates` | `/api/trainers/certificates` | GET, PATCH, DELETE, POST | POST | GET, PATCH, DELETE | 12 |
| `certificates_with_trainer_info` | `/api/certificates_with_trainer_info` | GET | — | GET | 1 |
| `chat_conversations` | `/api/chat/conversations` | GET, DELETE, PATCH, POST | GET | DELETE, PATCH, POST | 22 |
| `chat_presence` | `/api/chat_presence` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 14 |
| `client_crash_reports` | `/api/client_crash_reports` | GET, POST | — | GET, POST | 2 |
| `coach_chat_messages` | `/api/coach_chat_messages` | GET, POST | — | GET, POST | 2 |
| `coach_conversation_states` | `/api/coach_conversation_states` | GET, POST, DELETE | — | GET, POST, DELETE | 3 |
| `coach_conversation_summaries` | `/api/coach_conversation_summaries` | GET, POST | — | GET, POST | 2 |
| `coach_memories` | `/api/coach_memories` | GET, POST, DELETE | — | GET, POST, DELETE | 3 |
| `comment_reactions` | `/api/comment_reactions` | POST, DELETE | — | POST, DELETE | 2 |
| `commission_settings` | `/api/commission_settings` | GET, PATCH, POST | — | GET, PATCH, POST | 5 |
| `confidential_user_info` | `/api/confidential_user_info` | GET, POST, PATCH | — | GET, POST, PATCH | 14 |
| `custom_exercises` | `/api/custom_exercises` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 11 |
| `custom_music` | `/api/custom_music` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 14 |
| `device_tokens` | `/api/device_tokens` | GET, POST, PATCH | — | GET, POST, PATCH | 5 |
| `discount_codes` | `/api/discount_codes` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 13 |
| `discount_usages` | `/api/discount_usages` | POST, GET | — | POST, GET | 5 |
| `exercise_comments` | `/api/exercise_comments` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 4 |
| `food_logs` | `/api/client/food-logs` | GET, PATCH, POST, DELETE | GET, PATCH, POST, DELETE | — | 10 |
| `friendship_requests` | `/api/friendship_requests` | GET, PATCH, POST | — | GET, PATCH, POST | 17 |
| `friendship_requests_with_users` | `/api/friendship_requests_with_users` | GET | — | GET | 2 |
| `global_exercise_likes` | `/api/global_exercise_likes` | GET, PATCH, POST, DELETE | — | GET, PATCH, POST, DELETE | 7 |
| `global_food_likes` | `/api/global_food_likes` | GET | — | GET | 1 |
| `in_app_announcement_events` | `/api/in_app_announcement_events` | POST | — | POST | 1 |
| `in_app_announcements` | `/api/in_app_announcements` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 6 |
| `meal_plans` | `/api/client/meal-plans` | GET, PATCH, POST, DELETE | GET, PATCH, POST, DELETE | — | 34 |
| `notification_broadcast_requests` | `/api/notification_broadcast_requests` | POST, GET | — | POST, GET | 5 |
| `notifications` | `/api/notifications` | GET, DELETE, POST | GET | DELETE, POST | 12 |
| `payment_sessions` | `/api/payment_sessions` | POST, GET, PATCH | — | POST, GET, PATCH | 4 |
| `payment_transactions` | `/api/payment_transactions` | GET, POST, PATCH | — | GET, POST, PATCH | 27 |
| `payout_requests` | `/api/payout_requests` | GET, POST, PATCH | — | GET, POST, PATCH | 13 |
| `platform_revenue` | `/api/platform_revenue` | GET | — | GET | 2 |
| `professional_bodybuilders` | `/api/professional_bodybuilders` | GET | — | GET | 2 |
| `profiles` | `/api/client/profiles` | GET, PATCH, DELETE, POST | GET, PATCH | DELETE, POST | 54 |
| `progress_analyses` | `/api/progress_analyses` | POST, GET, DELETE | — | POST, GET, DELETE | 4 |
| `public_chat_messages` | `/api/public_chat_messages` | GET, PATCH, POST | — | GET, PATCH, POST | 6 |
| `public_chat_with_senders` | `/api/public_chat_with_senders` | GET | — | GET | 3 |
| `subscription_history` | `/api/subscription_history` | POST | — | POST | 1 |
| `subscriptions` | `/api/subscriptions` | GET, PATCH, POST | — | GET, PATCH, POST | 19 |
| `trainer_active_programs_v` | `/api/trainer_active_programs_v` | GET | — | GET | 1 |
| `trainer_channel_posts` | `/api/trainer_channel_posts` | GET, POST, PATCH | — | GET, POST, PATCH | 7 |
| `trainer_channels` | `/api/trainer_channels` | GET, POST, PATCH | — | GET, POST, PATCH | 4 |
| `trainer_clients` | `/api/trainer_clients` | GET, PATCH, DELETE, POST | — | GET, PATCH, DELETE, POST | 39 |
| `trainer_details` | `/api/trainers` | GET, POST, PATCH | GET | POST, PATCH | 4 |
| `trainer_escrow_admin_actions` | `/api/trainer_escrow_admin_actions` | POST | — | POST | 1 |
| `trainer_requests` | `/api/trainer_requests` | GET | — | GET | 1 |
| `trainer_reviews` | `/api/trainers/reviews` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 11 |
| `trainer_subscriptions` | `/api/trainer_subscriptions` | GET, PATCH, POST, DELETE | — | GET, PATCH, POST, DELETE | 56 |
| `user_activity_tracking` | `/api/user_activity_tracking` | GET, PATCH, POST | — | GET, PATCH, POST | 20 |
| `user_blocks` | `/api/user_blocks` | GET, POST, DELETE | — | GET, POST, DELETE | 5 |
| `user_exercise_favorites` | `/api/user_exercise_favorites` | POST, DELETE, GET | — | POST, DELETE, GET | 5 |
| `user_exercise_likes` | `/api/user_exercise_likes` | POST, DELETE, GET | — | POST, DELETE, GET | 4 |
| `user_feature_usage` | `/api/user_feature_usage` | GET, POST | — | GET, POST | 10 |
| `user_food_favorites` | `/api/user_food_favorites` | POST, DELETE, GET | — | POST, DELETE, GET | 5 |
| `user_food_likes` | `/api/user_food_likes` | POST, DELETE, GET | — | POST, DELETE, GET | 4 |
| `user_friends` | `/api/user_friends` | GET, DELETE | — | GET, DELETE | 12 |
| `user_friends_with_info` | `/api/user_friends_with_info` | GET | — | GET | 1 |
| `user_music_likes` | `/api/user_music_likes` | POST, DELETE, GET | — | POST, DELETE, GET | 4 |
| `user_notification_settings` | `/api/user_notification_settings` | GET, POST, DELETE | — | GET, POST, DELETE | 6 |
| `user_rankings` | `/api/user_rankings` | GET, PATCH, POST | — | GET, PATCH, POST | 12 |
| `wallet_transactions` | `/api/wallet/transactions` | POST, GET | GET | POST | 7 |
| `wallets` | `/api/wallet` | GET, POST, PATCH | GET | POST, PATCH | 28 |
| `weekly_weight_records` | `/api/weekly_weight_records` | GET, PATCH, POST, DELETE | — | GET, PATCH, POST, DELETE | 8 |
| `workout_daily_logs` | `/api/client/workout-daily-logs` | GET, PATCH, POST, DELETE | GET, PATCH, POST, DELETE | — | 14 |
| `workout_exercises` | `/api/workout_exercises` | POST, DELETE | — | POST, DELETE | 3 |
| `workout_logs` | `/api/workouts/logs` | POST, PATCH, GET | POST, GET | PATCH | 3 |
| `workout_programs` | `/api/client/workout-programs` | GET, PATCH, POST, DELETE | GET, PATCH, POST, DELETE | — | 60 |
| `workout_sets` | `/api/workout_sets` | POST | — | POST | 1 |
| `workouts` | `/api/workouts` | GET, POST, PATCH, DELETE | — | GET, POST, PATCH, DELETE | 4 |


### D. نام‌های RPC بدون endpoint متناظر

- `ai_exercises_list` — نمونه: `lib/services/ai_exercise_read_service.dart:13`
- `approve_certificate` — نمونه: `lib/trainer_ranking/services/certificate_service.dart:192`
- `cleanup_expired_payment_sessions` — نمونه: `lib/payment/services/payment_session_service.dart:158`
- `create_user_notification` — نمونه: `lib/notification/services/notification_data_service.dart:135`
- `decrement_exercise_likes` — نمونه: `lib/services/user_preferences_service.dart:251`
- `decrement_food_likes` — نمونه: `lib/services/user_preferences_service.dart:105`
- `delete_certificate` — نمونه: `lib/trainer_ranking/services/certificate_service.dart:115`
- `delete_notification` — نمونه: `lib/notification/repositories/notification_repository.dart:155`
- `delete_read_notifications` — نمونه: `lib/notification/repositories/notification_repository.dart:190`
- `exec_sql` — نمونه: `lib/services/food_service.dart:73`
- `get_pending_certificates` — نمونه: `lib/trainer_ranking/services/certificate_service.dart:169`
- `get_suggested_users` — نمونه: `lib/my_club/services/friendship_service.dart:134`
- `get_trainer_certificate_stats` — نمونه: `lib/trainer_ranking/services/certificate_service.dart:143`
- `get_unread_notification_count` — نمونه: `lib/notification/repositories/notification_repository.dart:104`
- `get_user_achievement_stats` — نمونه: `lib/achievements/services/achievement_database_service.dart:338`
- `increment_exercise_likes` — نمونه: `lib/services/user_preferences_service.dart:201`
- `increment_food_likes` — نمونه: `lib/services/user_preferences_service.dart:86`
- `increment_referral_count` — نمونه: `lib/services/referral_service.dart:69`
- `mark_all_notifications_as_read` — نمونه: `lib/notification/repositories/notification_repository.dart:138`
- `mark_notification_as_read` — نمونه: `lib/notification/repositories/notification_repository.dart:121`
- `record_platform_revenue` — نمونه: `lib/payment/services/commission_service.dart:174`
- `remove_friend_bidirectional` — نمونه: `lib/my_club/services/friendship_service.dart:473`
- `trainer_channel_soft_delete_post` — نمونه: `lib/trainer_channel/services/trainer_channel_service.dart:327`

### E. توابع قدیمی بدون endpoint متناظر

- `alert-client-crash` — نمونه: `lib/core/crash_report_service.dart:133`
- `openai-chat` — نمونه: `lib/ai/services/openai_coach_turn.dart:341`
- `send-chat-notification` — نمونه: `lib/notification/notification_service.dart:1257`
- `send-notifications` — نمونه: `lib/notification/notification_service.dart:1019`
- `send-program-sms` — نمونه: `lib/payment/services/trainer_program_sms_service.dart:42`

### F. خلاصه خطاهای لاگ پیوست

| کد، روش و مسیر | تعداد رخداد در همین فایل |
|---|---:|
| `404 GET /api/subscriptions` | 8 |
| `404 GET /api/coach_memories` | 5 |
| `404 GET /api/coach_conversation_summaries` | 5 |
| `404 GET /api/confidential_user_info` | 4 |
| `404 GET /api/weekly_weight_records` | 4 |
| `404 GET /api/chat_presence` | 3 |
| `404 GET /api/ai_exercises` | 2 |
| `404 GET /api/coach_conversation_states` | 2 |
| `404 GET /api/coach_chat_messages` | 1 |
| `404 GET /api/app_runtime_controls` | 1 |
| `404 POST /api/coach_chat_messages` | 1 |
| `404 POST /api/coach_conversation_summaries` | 1 |

Queryها و شناسه‌های شخصی از این خلاصه کنار گذاشته شده‌اند. تکرارها تعداد باگ مستقل نیستند.

