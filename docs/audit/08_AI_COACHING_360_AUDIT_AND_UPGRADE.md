# 08 — ممیزی ۳۶۰ درجه و ارتقای جامع بخش مربی هوشمند (AI Coaching Audit & Upgrade Blueprint)

- **تاریخ:** 2026-12-16
- **دامنه بررسی:** کل معماری مربی هوشمند (`lib/ai/`, `lib/features/coach/`, `lib/features/coach_chat/`, `lib/features/workout_program_request/`, `lib/features/session_analysis/`, `lib/features/live_workout/`, `lib/meal_log/`, `backend/src/modules/ai/`, `backend/src/modules/finance/`, `backend/src/modules/client/`)
- **روش‌شناسی:** الگوبرداری از بهترین استانداردهای جهانی (**Fitbod**, **RP Hypertrophy**, **Zing Coach**, **MacroFactor Workouts**, متدولوژی **Schoenfeld / Helms / Israetel / ACSM**) + ممیزی ۵ صندلی تخصصی مستقل + میز گرد هم‌گرایی و پیاده‌سازی در ۵ موج (Waves A–E).

---

## ۱. خلاصه اجرایی (قبل و بعد)

| حوزه | بحرانی‌ترین مشکلات کشف‌شده | ارتقای پیاده‌سازی‌شده و تاییدشده |
|---|---|---|
| **امنیت، هزینه و بک‌اند AI (Wave A)** | ۱) بن‌بست دوگانه خریدار واقعی `coach_pro` در ساخت اولین برنامه؛ ۲) سوءاستفاده ۴× ریپلی چت رایگان؛ ۳) اندپوینت‌های مرده بدون احراز هویت؛ ۴) نبود گارد ایمنی پزشکی/دوپینگ؛ ۵) دور زدن Rate Limit با `X-Forwarded-For` جعلی؛ ۶) قفل سراسری مشترک بین AI و درگاه زیبال. | پیاده‌سازی `AiSafetyService` قطعی (اورژانس ۱۱۵، استروئید/پپتید، گرسنگی افراطی)، قفل مدل به‌ازای هر قابلیت، سقف توکن روزانه کاربر و کل سیستم، حذف کامل اندپوینت‌های مرده، جداسازی قفل `ai:<userId>`، حل هر دو بن‌بست `coach_pro` با سازگاری عقب‌رو، و **دیپلوی زنده روی `https://api.gymaipro.ir`**. |
| **علم تمرین، کاتالوگ و ایمنی مفاصل (Wave B)** | ۱) باگ `muscleBucket()` که `shoulder_lateral`، `پشت پا` و `پشت بازو` را **پشت (Back)** می‌شمرد؛ ۲) ۳۵٪ حرکات «بدون تجهیزات» کاتالوگ در عمل دستگاه باشگاهی بودند؛ ۳) تزریق حرکت پا در روز «بالاتنه»؛ ۴) حذف شدن استراحت (`restSeconds`)، یادداشت جلسه و RIR هنگام ذخیره برنامه؛ ۵) امتیاز فشار کمر `0.0` برای زیربغل خم و رومانیایی؛ ۶) استراحت ۶۰ ثانیه‌ای اشتباه برای مرکب در چربی‌سوزی. | اصلاح اولویت `muscleBucket`، فیلتر نام دستگاه‌های باشگاهی در `LlmWorkoutCatalogCurator`، افزودن گارد `_isUpperDay` در Sanitizer و Validator، انتقال کامل `restSeconds`، `RIR`، `tempo`، `notes` و `isCompound` تا صفحه تمرین زنده، پوشش ایمنی کامل مفاصل (کمر L4-L5، زانو/مینیسک/ACL، شانه، مچ، آرنج، لگن، گردن، مچ پا، بارداری، فشار خون) و نقشه مزوسایکل ۴ هفته‌ای + Double Progression + تنظیم تخصصی بانوان و عضلات اولویت‌دار. |
| **مغز، حافظه، سرعت و ریاضی اکوسیستم (Wave C)** | ۱) باگ فاجعه‌بار زیررشته فارسی: کلمه «زن» داخل «وزنم/بزنم» جنسیت کاربر مرد را در حافظه به زن تغییر می‌داد و «۲ سال تمرین» سن را ۲ ثبت می‌کرد؛ ۲) اجرای دوگانه و سریالی ۱۳ Provider در هر پیام چت؛ ۳) قطع شدن ۹۵٪ سوالات تغذیه قبل از رسیدن به LLM؛ ۴) سقوط دائمی امتیاز ریکاوری به ۱۵؛ ۵) علامت معکوس تغییرات وزن در تحلیل پیشرفت و اشتباه تایپی «آبیاری»؛ ۶) تناقض ریاضی ماکرو و کالری در `MealNutritionTargets`. | تطبیق مرزبندی کلمات فارسی/لاتین در `EntityRuleEngine` + فیلتر منطقی مقادیر در `EntityExtractor` + اولویت مطلق DB پروفایل بر حافظه چت؛ موازی‌سازی `AIContextBuilder` و حذف لود دوگانه `CoachPreviewSeedLoader` (~۲× سریع‌تر)؛ افزایش بودجه پرامپت به `10,000` توکن با JSON فشرده؛ باز کردن مسیر LLM برای سوالات تغذیه/مکمل/تمرین؛ اصلاح ریکاوری روز استراحت، تاریخچه وزن، فرکانس هفتگی، ایزوله‌سازی کش محلی وعده‌ها به‌ازای `userId` و هم‌ترازی دقیق `P×4 + C×4 + F×9 = kcal`. |
| **UX، قیف فروش و تبدیل خریدار (Wave D)** | ۱) `coachPro` فاقد قابلیت `analyzeProgress` بود (خریدار پولی رد می‌شد!)؛ ۲) در شیت خرید، دکمه طلایی اصلی «کیف پول» در موجودی صفر غیرفعال بود و کارت بانکی زیبال دکمه فرعی بود؛ ۳) دو شیت تودرتو قبل از خرید؛ ۴) سه بن‌بست بدون CTA خرید در اوج نیاز کاربر (سقف چت، درخواست برنامه در چت، اصلاح برنامه بعد از تمرین)؛ ۵) سرریز `CoachOrbitMenu` در گوشی‌های ۳۶۰px؛ ۶) نمایش کارت بتا `_DemoNoticeCard` در صفحه اشتراک؛ ۷) ۶ فایل یتیم و مرده. | افزودن `analyzeProgress` به `coachPro`؛ اولویت هوشمند دکمه طلایی **پرداخت آنلاین با کارت بانکی** هنگام کمبود موجودی کیف پول؛ افزودن لنگر ارزش روزانه (`حدود ۳,۰۰۰ تومان در روز`) و ضمانت «بدون تمدید خودکار»؛ جمع‌شدن فیلد کد تخفیف پشت دکمه «کد تخفیف داری؟»؛ افزودن **کارت پیش‌نمایش نقشه شخصی برنامه** قبل از پرداخت؛ تبدیل هر ۳ بن‌بست به دکمه‌های طلایی ۱-کلیکه؛ ریسپانسیوسازی و تقارن ۱۲۰ درجه‌ای `CoachOrbitMenu`؛ ارتقای Markdown چت و حذف لودر دوگانه؛ پاک‌سازی کامل ۶ فایل مرده. |

---

## ۲. معماری امنیتی و بهینه‌سازی هزینه AI (مستقر روی پروداکشن)

### الف) مسیرهای بک‌اند ارتقایافته (`backend/src/`)
1. **[ai-safety.service.ts](file:///d:/gymaipro/backend/src/modules/ai/ai-safety.service.ts)** *(جدید)*:
   - طبقه‌بندی قطعی پیش از ارسال به LLM (صفر توکن مصرفی در موارد مسدودشده) برای:
     - **اورژانس پزشکی (۱۱۵):** درد قفسه سینه، تنگی نفس شدید، سرگیجه/غش، بی‌حسی اندام/درد تیرکشنده حاد دیسک کمر.
     - **مواد نیروزا و دوپینگ:** استروئید آنابولیک، تستوسترون تزریقی، ترنبولون، سارمز (SARMs)، کلن‌بوترول، پپتیدها.
     - **اختلالات خوردن و گرسنگی افراطی:** رژیم‌های زیر ۵۰۰ کالری، وادار کردن به استفراغ، قرص‌های لاغری غیرمجاز.
   - تزریق `rootSystemPrompt` تغییرناپذیر در سمت سرور برای قفل‌کردن دامنه گفتگو صرفاً روی فیتنس، تغذیه و ریکاوری.
2. **[ai-proxy.ts](file:///d:/gymaipro/backend/src/modules/ai/ai-proxy.ts)**:
   - مسیریابی مدل بر اساس `feature` (مدل‌های سبک مانند چت و خلاصه‌سازی قفل روی `gemini-2.5-flash-lite` با هزینه `$0.10/$0.40`؛ ساخت برنامه و تحلیل پیشرفت روی `gemini-2.5-flash` با هزینه `$0.30/$2.50`).
   - اسکیمای کاننیکال ابزارها سمت سرور (۹ ابزار، سازگار با Gemini بدون `additionalProperties: false`) و پاک‌سازی امن `tool_calls`.
   - سقف روزانه توکن هر کاربر (`AI_FREE_DAILY_TOKEN_CAP=45000`، `AI_PAID_DAILY_TOKEN_CAP=250000`) + مدارقطع‌کن سراسری (`AI_GLOBAL_DAILY_TOKEN_CAP=10000000`).
   - یک بار تلاش مجدد خودکار در خطاهای موقت `502/503/504` و لاگ‌گذاری غیرمسدودکننده در `AiChatLog`.
3. **[finance.service.ts](file:///d:/gymaipro/backend/src/modules/finance/finance.service.ts)** و **[client.service.ts](file:///d:/gymaipro/backend/src/modules/client/client.service.ts)**:
   - قفل‌های تراکنشی مجزا با `scopeKey: ai:<userId>` (بدون تداخل با قفل‌های مالی درگاه زیبال و کیف پول).
   - رفع بن‌بست دوگانه خریدار `coach_pro` پیش از تحویل اولین برنامه (`authorizeWorkoutGeneration` + پذیرش `trainer_id == AI_TRAINER_ID` با ذخیره `trainerId: null` برای سازگاری با APK قبلی و جدید).
   - بستن حفره ۴× چت رایگان (تکرار `requestKey` فقط در نوبت بازگشت ابزار مجاز است + سقف منصفانه روزانه `80` پیام برای اشتراک پولی).
   - اضافه شدن `active_meal_plan_id` به فیلدهای مجاز پروفایل کاربر.
4. **[rate-limit.guard.ts](file:///d:/gymaipro/backend/src/common/guards/rate-limit.guard.ts)**:
   - استفاده از `req.ip` تاییدشده پشت Nginx (`trust proxy: 1`) به جای هدر جعلی `X-Forwarded-For`، و کلیدگذاری مسیرهای لاگین‌شده با `uid:<userId>`.
5. **پاک‌سازی کدهای مرده:** حذف `ai.controller.ts`، `ai.service.ts` و `dto/ai.dto.ts`.

---

## ۳. ارتقای موتور علم تمرین و ایمنی بیومکانیکی (Wave B)

- **[workout_science.dart](file:///d:/gymaipro/lib/ai/knowledge/workout_science.dart):**
  - اصلاح اولویت `muscleBucket()` (بررسی شانه/دلتوئید، همسترینگ/پشت پا و سه‌سر/پشت بازو پیش از پشت/لت).
  - جداسازی حجم هدف کات (`fatLoss`) به میزان ~۲۰٪ کمتر از حجم (`hypertrophy`) برای حفظ ریکاوری در کسری کالری، همراه با استراحت ۱۲۰ ثانیه‌ای برای حرکات مرکب (Schoenfeld 2016) و فرکانس ۲× هفتگی برای برنامه‌های ۳ روزه.
  - اصلاح `isCompoundExercise()` (افزودن بارفیکس، زیربغل، قایقی، دیپ، هیپ‌تراست، رومانیایی و حذف حرکات تک‌مفصلی مانند فیس‌پول و ساق).
- **[llm_workout_catalog_curator.dart](file:///d:/gymaipro/lib/ai/workout/generator/llm_workout_catalog_curator.dart)** و **[ai_exercise_muscle_normalizer.dart](file:///d:/gymaipro/lib/ai/exercise/ai_exercise_muscle_normalizer.dart):**
  - متد `looksLikeGymMachineOrCable()` برای حذف دستگاه‌های باشگاهی اشتباهاً برچسب‌خورده با «بدون تجهیزات» در برنامه‌های خانگی.
  - اصلاح `isFullGym` (تنها برای «باشگاه کامل»، نه صرفاً ترکیب «هالتر + دمبل» خانگی).
- **[llm_workout_science_brief.dart](file:///d:/gymaipro/lib/ai/workout/generator/llm_workout_science_brief.dart)**، **[workout_session_labels.dart](file:///d:/gymaipro/lib/ai/workout/labels/workout_session_labels.dart)**، **[llm_workout_program_generator.dart](file:///d:/gymaipro/lib/ai/workout/generator/llm_workout_program_generator.dart)** و **[ai_to_stored_workout_program_mapper.dart](file:///d:/gymaipro/lib/features/workout_program_request/application/ai_to_stored_workout_program_mapper.dart):**
  - یکپارچه‌سازی اسپلیت‌ها (`forProfile`: مبتدی ۳ روز = تمام‌بدن ×۳؛ متوسط ۳ روز = فشار/کشش/پا؛ ۴ روز = بالاتنه/پایین‌تنه ×۲؛ ۵ روز = PPL + Upper/Lower؛ ۶ روز = PPL ×۲).
  - تزریق نقشه پیشرفت ۴ هفته‌ای (مزوسایکل + Double Progression + دیلود هفته ۴)، تنظیمات تخصصی بانوان/باسن، اولویت عضلانی (+۳ تا ۴ ست) و راهنمای تمرین خانگی (۱۰–۲۰ تکرار کنترل‌شده).
  - انتقال کامل `isCompound`، `restSeconds`، `RIR`، `tempo` و `notes` از خروجی LLM و Sanitizer تا مدل ذخیره‌شده `NormalExercise` و نمایش در صفحه تمرین زنده.
- **[llm_workout_program_sanitizer.dart](file:///d:/gymaipro/lib/ai/workout/generator/llm_workout_program_sanitizer.dart)** و **[llm_workout_program_validator.dart](file:///d:/gymaipro/lib/ai/workout/generator/llm_workout_program_validator.dart):**
  - افزودن `_isUpperDay` و `isUpperOk/isUpperForeign` تا هرگز حرکت پا وارد روز بالاتنه نشود و `restSeconds` در تمام مراحل Sanitizer حفظ گردد.
- **[exercise_profile_mapper.dart](file:///d:/gymaipro/lib/ai/exercise/models/exercise_profile_mapper.dart)**، **[exercise_safety_engine.dart](file:///d:/gymaipro/lib/ai/exercise/safety/exercise_safety_engine.dart)**، **[exercise_replacement_engine.dart](file:///d:/gymaipro/lib/ai/exercise/replacement/exercise_replacement_engine.dart)** و **[workout_review/](file:///d:/gymaipro/lib/ai/workout_review/):**
  - نگاشت دقیق بار مفصلی (ستون فقرات L4-L5، زانو، شانه با مستثنی‌کردن فیس‌پول/نشر خم، مچ، آرنج، لگن) و غربالگری آسیب‌های جدید (مینیسک/ACL، مچ، آرنج، لگن، گردن، مچ پا، بارداری، فشار خون).
  - الزام `sameMuscle` در جایگزینی حرکات تک‌مفصلی و کالیبراسیون اخطار `tooMuchKneeStress` بر اساس وجود یا عدم وجود آسیب زانو + جریمه حجم بالای مبتدی (`> 54` ست هفتگی) در امتیاز حجم.

---

## ۴. ارتقای مغز، حافظه، سرعت و ریاضی اکوسیستم (Wave C)

- **صحت حافظه (`EntityRuleEngine`, `EntityRegistry`, `EntityExtractor`, `CoachContextAssembler`, `MemoryFactConfirmationService`):**
  - مرزبندی کلمات فارسی/لاتین (`[\p{L}\p{N}\u200c]`)، فیلتر حدود منطقی سن (`13–95`)، وزن (`30–250`)، قد (`110–235`)، خواب و آب، اولویت مطلق DB پروفایل بر حافظه چت، و محدود کردن تایید حافظه به پاسخ‌های کوتاه و مستقل (`<= 3` کلمه و بدون علامت سوال).
- **سرعت و کیفیت کانتکست (`AIContextBuilder`, `CoachChatFacade`, `CoachChatViewModel`, `PromptBudget`, `PromptPackageRenderer`, `CoachPromptOptimizer`):**
  - موازی‌سازی `buildForProviders` با `Future.wait`، حذف لود دوگانه `CoachPreviewSeedLoader` در حالت `CoachV2`، نگهداری یک نمونه واحد از `CoachChatFacade` در `CoachChatViewModel`، ارتقای `PromptBudget.standard` به `10,000` توکن با JSON فشرده و حفظ ساختاریافته Heatmap و Workout.
- **باز کردن مسیر LLM (`CoachBrain`, `KnowledgeRegistry`, `CoachSkillRegistry`, `CoachChatCompletionService`):**
  - بررسی واقعی `context.nutrition.isNotEmpty`، اختیاری کردن `restrictions` و `activeProgram` برای سوالات عمومی، حذف ربودن `progressAnalysis` توسط `HeatmapSkill`، و محدود کردن میان‌بر محلی تغذیه صرفاً به سوالات صریح «وضعیت امروز».
- **ریاضی ریکاوری، پیشرفت و تغذیه (`LiveWorkoutCompletionService`, `SessionAnalysisCompletionSignals`, `WorkoutBlueprintBuilder`, `AIProgressAnalysisService`, `RuleBasedProgressAnalysisEngine`, `MealNutritionTargets`, `MealLogService`, `NutritionContextProvider`, `CoachChatToolExecutor`):**
  - اعمال ریکاوری روزهای استراحت پیش از کسر خستگی جلسه جدید (پایان قفل‌شدن روی ۱۵).
  - اصلاح آستانه هیت‌مپ در `WorkoutBlueprintBuilder` برای مقیاس ۰–۱۰۰ با شرط روزهای تمرین.
  - اصلاح برش ۲۰ وزن آخر، جهت صحیح تغییر وزن (جدید منهای قدیم)، فرکانس هفتگی بر مبنای `periodDays / 7`، اصلاح تایپوی «آبیاری» به «آب‌رسانی»، ثبت مصرف سهمیه فقط پس از موفقیت، هم‌ترازی دقیق ماکرو و کالری با سقف پروتئین علمی در BMI > 30، نمایش واقعی اضافه کالری مصرفی، ادغام هدف محلی تغذیه (`NutritionGoalService.mergeLocalGoalIntoProfile`) و ایزوله‌سازی کش محلی وعده‌ها به‌ازای `userId`.

---

## ۵. بازطراحی UI/UX، قیف فروش و پاک‌سازی (Wave D)

- **حق دسترسی و قفل ارزش:** افزودن `CoachCapability.analyzeProgress` به `CoachSubscriptionPlan.coachPro` و باز کردن ۳ تحلیل پیشرفت رایگان در `CoachHomeScreen`.
- **شیت پرداخت بهینه‌شده (`CoachPlanPurchaseSheet`):** دکمه طلایی اصلی هوشمند (پرداخت آنلاین با کارت بانکی هنگام کمبود موجودی کیف پول)، لنگر قیمت روزانه و ضمانت «بدون تمدید خودکار»، فیلد کد تخفیف جمع‌شونده («کد تخفیف داری؟»)، نام فارسی «مربی هوشمند جیم‌آی» و حذف ناوبری دوگانه پس از پرداخت.
- **حذف بن‌بست‌های فروش:** افزودن کارت پیش‌نمایش نقشه شخصی برنامه (`_BlueprintTeaserCard`) در فرم درخواست برنامه + باز شدن مستقیم شیت پرداخت؛ افزودن دکمه‌های تبدیل طلایی در بن‌بست سقف چت (`CoachChatComposer`)، حباب هدایت برنامه (`CoachChatMessageBubble`) و شیت قفل اصلاح برنامه پس از تمرین (`SessionAnalysisBody`)؛ افزودن دکمه مربی هوشمند در صفحه خالی `MyProgramsScreen`؛ اصلاح پیام‌های اشتباه در `ProgressUsageBanner`، `SubscriptionScreen` و `DashboardAiBanner`.
- **بهبود تجربه چت و هاب مربی:** ریسپانسیوسازی و تقارن ۱۲۰ درجه‌ای `CoachOrbitMenu` بدون Overflow در نمایشگرهای ۳۶۰px، حذف ابزارهای تکراری، حذف لودر دوگانه در `CoachChatScreen`، رندر تیترها/بولت‌ها/کد/نشانگر استریم در حباب پیام، و پاک‌سازی کامل ۶ فایل مرده (`ai_hub_screen.dart`, `ai_feature_card.dart`, `chat_bubble.dart`, `typing_indicator.dart`, `rule_based_workout_program_engine.dart`, `rule_based_program_variety_store.dart`).

---

## ۶. نتایج تایید و استقرار (Wave E)

- **بک‌اند محلی و پروداکشن (`api.gymaipro.ir`):** `nest build` ✅ | `npm test` **36 / 36 PASS** ✅ | `gymaipro-api: active` ✅ | `niventa-api: active` (کاملاً ایزوله و دست‌نخورده) ✅ | `/api/health/ready` → `200 OK` ✅
- **فلاتر:** `flutter analyze` با **۰ خطای کامپایل** ✅ | کل سوئیت تست فلاتر **580 / 580 PASS** (شامل ۸ تست رگرسیون جدید در `test/ai/ai_coaching_360_upgrades_test.dart`) ✅
