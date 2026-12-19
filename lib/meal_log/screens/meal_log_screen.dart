import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
// Controllers
import 'package:gymaipro/meal_log/controllers/meal_log_controller.dart';
// Screens
import 'package:gymaipro/meal_log/screens/add_food_screen.dart';
import 'package:gymaipro/meal_log/models/food_log.dart';
import 'package:gymaipro/meal_log/models/food_log_item.dart';
import 'package:gymaipro/meal_log/models/food_meal_log.dart';
// Services
import 'package:gymaipro/meal_log/services/meal_insight_engine.dart';
import 'package:gymaipro/meal_log/services/meal_log_service.dart';
// Utils
import 'package:gymaipro/meal_log/utils/meal_plan_mapper.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:shamsi_date/shamsi_date.dart';
// Widgets
import 'package:gymaipro/meal_log/widgets/meal_insight_card.dart';
import 'package:gymaipro/meal_log/widgets/daily_calorie_summary.dart';
import 'package:gymaipro/meal_log/dialogs/persian_food_log_date_picker_dialog.dart';
import 'package:gymaipro/meal_log/widgets/date_separator_widget.dart';
import 'package:gymaipro/meal_log/widgets/amount_keypad_sheet.dart';
import 'package:gymaipro/widgets/food_serving_amount_sheet.dart';
import 'package:gymaipro/meal_log/widgets/meal_log_app_bar.dart';
import 'package:gymaipro/meal_log/widgets/meals_list_widget.dart';
import 'package:gymaipro/meal_log/widgets/nutrition_goal_sheet.dart';
import 'package:gymaipro/meal_log/widgets/substitute_food_dialog.dart';
import 'package:gymaipro/meal_log/widgets/supplement_card.dart';
import 'package:gymaipro/meal_log/widgets/trainer_supervision_card.dart';
import 'package:gymaipro/meal_log/widgets/water_intake_strip.dart';
import 'package:gymaipro/meal_log/services/nutrition_goal_service.dart';
import 'package:gymaipro/meal_log/services/water_log_service.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/models/meal_plan.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:gymaipro/meal_plan_builder/services/meal_plan_service.dart';
import 'package:gymaipro/services/food_service.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/weekly_weight_service.dart';
import 'package:gymaipro/services/active_meal_plan_service.dart';
import 'package:gymaipro/core/backend_client.dart';
// Theme
import 'package:gymaipro/theme/app_theme.dart';

class FoodLogScreen extends StatefulWidget {
  const FoodLogScreen({super.key, this.mealPlanId});

  final String? mealPlanId;

  @override
  State<FoodLogScreen> createState() => _FoodLogScreenState();
}

class _FoodLogScreenState extends State<FoodLogScreen> {
  final FoodService _foodService = FoodService();
  final MealLogService _foodLogService = MealLogService();
  final MealLogController _controller = MealLogController();
  final ActiveMealPlanService _activeMealPlanService = ActiveMealPlanService();

  List<Food> _allFoods = [];
  bool _isLoading = true;
  FoodLog? _currentLog;
  DateTime _selectedDate = DateTime.now();
  MealPlan? _selectedPlan;
  int? _selectedSession;
  String? _activeMealPlanId;

  MealInsightResult _mealInsight = MealInsightResult.empty;

  // Calendar preloaded data
  Map<DateTime, bool> _preloadedFoodLogDates = {};
  Map<DateTime, double> _preloadedCaloriesByDate = {};

  Map<String, dynamic>? _profileData;
  bool _profileInitialized = false;
  int _dateLoadToken = 0;

  String? get _currentUserId {
    final profileId = _profileData?['id'] as String?;
    if (profileId != null && profileId.isNotEmpty) return profileId;
    return GymBackend.instance.client.auth.currentUser?.id;
  }

  @override
  void initState() {
    super.initState();
    // محتوا فقط بعد از آماده شدن داده نشون داده می‌شه (بدون کش در فریم اول)
    _syncAllLocalLogsAndLoad();
    _loadProfileData();
    _loadMealPlanIfNeeded();
  }

  @override
  void dispose() {
    unawaited(_controller.flushPendingSaves());
    super.dispose();
  }

  Future<void> _loadMealPlanIfNeeded() async {
    String? mealPlanId = widget.mealPlanId;

    // اگر mealPlanId از route نیامده باشد، از active meal plan service بخوانیم
    if (mealPlanId == null || mealPlanId.isEmpty) {
      mealPlanId = await _activeMealPlanService.getActiveMealPlanId();
    }

    // ذخیره mealPlanId برای استفاده در build
    SafeSetState.call(this, () {
      _activeMealPlanId = mealPlanId;
    });

    if (mealPlanId != null && mealPlanId.isNotEmpty) {
      try {
        final mealPlanService = MealPlanService();
        final plan = await mealPlanService.getPlanById(mealPlanId);
        if (plan != null) {
          final lastSession = await _foodLogService.loadLastSessionLocal(
            _selectedDate,
          );
          SafeSetState.call(this, () {
            _selectedPlan = plan;
            // بارگذاری آخرین سشن انتخاب شده (اگر وجود داشته باشد)
            _selectedSession = lastSession ?? 0; // پیش‌فرض: جلسه اول
          });
          await _mapPlanToLogIfNeeded();
        }
      } catch (e) {
        debugPrint('خطا در بارگذاری meal plan: $e');
      }
    }
  }

  bool _shouldShowTrainerCard() {
    // اگر mealPlanId از route آمده باشد یا active meal plan وجود داشته باشد
    return (widget.mealPlanId != null && widget.mealPlanId!.isNotEmpty) ||
        _selectedPlan != null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // پروفایل فقط یک‌بار در initState بارگذاری می‌شود — فراخوانی مجدد اینجا
    // باعث setState و fetch تکراری و jank می‌شد.
  }

  Future<void> _loadProfileData({bool force = false}) async {
    if (_profileInitialized && !force) return;

    final cacheService = DashboardCacheService();
    try {
      // بررسی کش برای profile data
      if (!force) {
        final Map<String, dynamic>? cachedProfileData = cacheService
            .getProfileData();
        if (cachedProfileData != null) {
          final merged = await NutritionGoalService.mergeLocalGoalIntoProfile(
            Map<String, dynamic>.from(cachedProfileData),
          );
          cacheService.setProfileData(merged);
          SafeSetState.call(this, () {
            _profileData = merged;
          });
          _refreshMealIntelligence();
          _profileInitialized = true;
          return;
        }
      } else {
        cacheService.invalidateDashboard();
      }

      // بارگذاری از API
      final profileData = await SimpleProfileService.getCurrentProfile();

      if (profileData != null && mounted) {
        // بارگذاری آخرین وزن ثبت شده (user_id در weekly_weights به profiles.id اشاره دارد)
        double? latestWeight;
        try {
          final profileId = profileData['id'] as String?;
          if (profileId != null) {
            latestWeight = await WeeklyWeightService.getLatestWeight(profileId);
            if (latestWeight != null) {
              cacheService.setLatestWeight(latestWeight);
            }
          }
        } catch (e) {
          // Error handled silently
        }

        final builtProfileData = _buildProfileData(profileData, latestWeight);
        final merged = await NutritionGoalService.mergeLocalGoalIntoProfile(
          Map<String, dynamic>.from(builtProfileData),
        );

        // ذخیره در کش
        cacheService.setProfileData(merged);

        SafeSetState.call(this, () {
          _profileData = merged;
        });
        _refreshMealIntelligence();
      }
      _profileInitialized = true;
    } catch (e) {
      // Error handled silently
    }
  }

  Map<String, dynamic> _buildProfileData(
    Map<String, dynamic> profileData,
    double? latestWeight,
  ) {
    return {
      'id': profileData['id'] ?? '',
      'first_name': profileData['first_name'] ?? '',
      'last_name': profileData['last_name'] ?? '',
      'height': profileData['height']?.toString() ?? '0',
      'weight': profileData['weight']?.toString() ?? '0',
      'arm_circumference': profileData['arm_circumference']?.toString() ?? '',
      'chest_circumference':
          profileData['chest_circumference']?.toString() ?? '',
      'waist_circumference':
          profileData['waist_circumference']?.toString() ?? '',
      'hip_circumference': profileData['hip_circumference']?.toString() ?? '',
      'experience_level': profileData['experience_level'] ?? '',
      'preferred_training_days':
          profileData['preferred_training_days']?.join(',') ?? '',
      'preferred_training_time': profileData['preferred_training_time'] ?? '',
      'fitness_goals': profileData['fitness_goals']?.join(',') ?? '',
      'medical_conditions': profileData['medical_conditions']?.join(',') ?? '',
      'dietary_preferences':
          profileData['dietary_preferences']?.join(',') ?? '',
      'birth_date': profileData['birth_date']?.toString() ?? '',
      'gender': profileData['gender'] ?? 'male',
      'activity_level': profileData['activity_level'] ?? 'moderate',
      'weight_history': (profileData['weight_history'] as List<dynamic>?) ?? [],
      'username': profileData['username'] ?? '',
      'phone_number': profileData['phone_number'] ?? '',
      'avatar_url': profileData['avatar_url'] ?? '',
      'role': profileData['role'] ?? 'athlete',
      'latest_weight': latestWeight,
      'nutrition_goal_mode': profileData['nutrition_goal_mode'],
      'target_weight_kg': profileData['target_weight_kg'],
      'weekly_rate_kg': profileData['weekly_rate_kg'],
      'calorie_goal_kcal': profileData['calorie_goal_kcal'],
      'calorie_goal_source': profileData['calorie_goal_source'],
      'calorie_goal_updated_at': profileData['calorie_goal_updated_at'],
      'goal_reached_at': profileData['goal_reached_at'],
    };
  }

  Future<void> _openNutritionGoal() async {
    final saved = await NutritionGoalSheet.show(
      context,
      profileData: _profileData,
    );
    if (!mounted || saved != true) return;

    await _loadProfileData(force: true);
    if (!mounted) return;

    final reached = await NutritionGoalService().checkGoalReached(
      profileOverride: _profileData,
    );
    if (!mounted) return;

    if (reached != null) {
      await _loadProfileData(force: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'آفرین! به وزن هدف رسیدی. از الان هدف حفظ وزن '
            '(${reached.next.calorieGoalKcal} کالری) فعال شد.',
          ),
        ),
      );
    }
  }

  Future<void> _syncAllLocalLogsAndLoad() async {
    unawaited(_foodLogService.syncAllLocalLogsToDatabase());
    await _loadData();
  }

  Future<void> _loadData() async {
    final cachedFoods = await _foodService.getFoodsFromCache();
    final localLogFuture = _foodLogService.loadLogLocal(_selectedDate);

    FoodLog? localLog;
    try {
      localLog = await localLogFuture;
    } catch (_) {}

    final logToShow = localLog ?? _buildEmptyLogForDate(_selectedDate);
    final hasCachedFoods = cachedFoods != null && cachedFoods.isNotEmpty;

    if (hasCachedFoods) {
      SafeSetState.call(this, () {
        _currentLog = logToShow;
        _allFoods = cachedFoods;
        _isLoading = false;
      });
    } else {
      SafeSetState.call(this, () => _isLoading = true);
    }

    List<Food> foods;
    try {
      foods = await _foodService.getFoods();
    } catch (e) {
      foods = cachedFoods ?? [];
    }

    SafeSetState.call(this, () {
      _currentLog = logToShow;
      _allFoods = foods;
      _isLoading = false;
    });

    await _loadCurrentLog(refreshInsight: false);
    unawaited(
      _preloadCalendarData().then((_) {
        if (mounted) _refreshMealIntelligence();
      }),
    );
  }

  Future<void> _preloadCalendarData() async {
    try {
      final client = GymBackend.instance.client;
      final userId = _currentUserId;
      if (userId == null) return;

      // محاسبه محدوده تاریخ ماه جاری
      final now = DateTime.now();
      final gregorian = Gregorian.fromDateTime(now);
      final jalali = gregorian.toJalali();
      final startJalali = Jalali(jalali.year, jalali.month);
      final endJalali = Jalali(
        jalali.year,
        jalali.month,
        _getDaysInMonth(jalali.year, jalali.month),
      );
      final startDate = startJalali.toGregorian().toDateTime();
      final endDate = endJalali.toGregorian().toDateTime();
      final startDateString = startDate.toIso8601String().substring(0, 10);
      final endDateString = endDate.toIso8601String().substring(0, 10);

      final response = await client
          .from('food_logs')
          .select('log_date, meals')
          .eq('user_id', userId)
          .gte('log_date', startDateString)
          .lte('log_date', endDateString);

      final Map<DateTime, bool> logDates = {};
      final Map<DateTime, double> caloriesMap = {};

      for (final entry in response) {
        if (entry['log_date'] != null) {
          final date = DateTime.parse(entry['log_date'] as String);
          final dateKey = DateTime(date.year, date.month, date.day);
          logDates[dateKey] = true;

          // محاسبه کالری برای این روز
          if (entry['meals'] != null) {
            try {
              final mealsJson = entry['meals'] as List<dynamic>;
              final meals = mealsJson
                  .map((m) => FoodMealLog.fromJson(m as Map<String, dynamic>))
                  .toList();

              final totals = MealLogUtils.calculateTotals(meals, _allFoods);
              caloriesMap[dateKey] = totals['calories'] ?? 0;
            } catch (e) {
              debugPrint('Error calculating calories for date: $e');
              caloriesMap[dateKey] = 0;
            }
          }
        }
      }

      SafeSetState.call(this, () {
        _preloadedFoodLogDates = logDates;
        _preloadedCaloriesByDate = caloriesMap;
      });
    } catch (e) {
      debugPrint('Error preloading calendar data: $e');
    }
  }

  int _getDaysInMonth(int year, int month) {
    if (month <= 6) return 31;
    if (month <= 11) return 30;
    return Jalali(year).isLeapYear() ? 30 : 29;
  }

  FoodLog _buildEmptyLogForDate(DateTime date) {
    final userId = GymBackend.instance.client.auth.currentUser?.id ?? '';
    return FoodLog(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      logDate: date,
      meals: [
        FoodMealLog(title: 'صبحانه', foods: []),
        FoodMealLog(title: 'میان‌وعده 1', foods: []),
        FoodMealLog(title: 'ناهار', foods: []),
        FoodMealLog(title: 'میان‌وعده 2', foods: []),
        FoodMealLog(title: 'شام', foods: []),
        FoodMealLog(title: 'میان‌وعده 3', foods: []),
      ],
      supplements: [],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _loadCurrentLog({bool refreshInsight = true}) async {
    var log = await _foodLogService.getLogForDate(_selectedDate);

    if (log == null) {
      final userId = _currentUserId;
      if (userId != null) {
        log = FoodLog(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: userId,
          logDate: _selectedDate,
          meals: [
            FoodMealLog(title: 'صبحانه', foods: []),
            FoodMealLog(title: 'میان‌وعده 1', foods: []),
            FoodMealLog(title: 'ناهار', foods: []),
            FoodMealLog(title: 'میان‌وعده 2', foods: []),
            FoodMealLog(title: 'شام', foods: []),
            FoodMealLog(title: 'میان‌وعده 3', foods: []),
          ],
          supplements: [],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await _foodLogService.saveLogLocal(log);
        // سعی در sync به دیتابیس (اگر آنلاین باشیم)
        try {
          await _foodLogService.saveLog(log, trackRanking: false);
        } catch (e) {
          // اگر آنلاین نبودیم، فقط local ذخیره شده
        }
      }
    }

    SafeSetState.call(this, () {
      _currentLog = log;
    });

    // Always try to map plan data if plan is selected and log is empty
    await _mapPlanToLogIfNeeded();

    // Ensure all standard meals exist in log (even if empty)
    await _ensureStandardMeals();
    if (refreshInsight) _refreshMealIntelligence();
  }

  bool get _isFreeLoggingMode => !_shouldShowTrainerCard();

  void _refreshMealIntelligence() {
    if (!_isFreeLoggingMode || !mounted) return;

    final insight = MealInsightEngine.analyze(
      meals: _currentLog?.meals ?? const [],
      allFoods: _allFoods,
      profileData: _profileData,
      loggedDates: _preloadedFoodLogDates,
      referenceTime: _isTodaySelected ? DateTime.now() : _selectedDate,
    );

    if (!_insightChanged(insight)) return;
    SafeSetState.call(this, () => _mealInsight = insight);
  }

  bool _insightChanged(MealInsightResult next) {
    final current = _mealInsight;
    if (current.message != next.message) return true;
    if (current.tone != next.tone) return true;
    if (current.streakDays != next.streakDays) return true;
    if (current.highlightMealTitle != next.highlightMealTitle) return true;
    if (current.barGuidance.message != next.barGuidance.message) return true;
    if (current.barGuidance.tone != next.barGuidance.tone) return true;
    if (current.suggestions.length != next.suggestions.length) return true;
    for (var i = 0; i < next.suggestions.length; i++) {
      if (current.suggestions[i].foodId != next.suggestions[i].foodId) {
        return true;
      }
    }
    return false;
  }

  bool get _isTodaySelected {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
  }

  void _markSelectedDateLogged() {
    final key = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    _preloadedFoodLogDates[key] = true;
  }

  void _afterLogUpdated() {
    _markSelectedDateLogged();
    _refreshMealIntelligence();
  }

  Future<void> _ensureCurrentLogInitialized() async {
    if (_currentLog != null) return;

    final userId = _currentUserId ?? '';
    final newLog = FoodLog(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      logDate: _selectedDate,
      meals: [],
      supplements: [],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    SafeSetState.call(this, () => _currentLog = newLog);
    await _foodLogService.saveLogLocal(newLog);
    unawaited(
      _foodLogService.saveLog(newLog, trackRanking: false).catchError((_) {}),
    );
    await _ensureStandardMeals();
  }

  Future<void> _addFoodDirectly({
    required Food food,
    required double amount,
    required String unit,
    required String mealTitle,
  }) async {
    await _ensureCurrentLogInitialized();

    final mealExists = _currentLog!.meals.any(
      (meal) => meal.title == mealTitle,
    );
    if (!mealExists) {
      SafeSetState.call(this, () {
        _currentLog!.meals.add(FoodMealLog(title: mealTitle, foods: []));
      });
      await _foodLogService.saveLogLocal(_currentLog!);
    }

    final updatedLog = await _controller.addFoodToMeal(
      currentLog: _currentLog!,
      mealTitle: mealTitle,
      food: food,
      amount: amount,
      unit: unit,
    );

    SafeSetState.call(this, () => _currentLog = updatedLog);
    _afterLogUpdated();
  }

  String _resolveMealTitle({String? preferred}) {
    if (preferred != null &&
        preferred.isNotEmpty &&
        MealInsightEngine.isStandardMealTitle(preferred)) {
      return preferred;
    }
    return MealInsightEngine.suggestedMealForHour(DateTime.now().hour);
  }

  Future<Map<String, dynamic>?> _pickFoodAmount({
    required Food food,
    required String mealTitle,
    double? initialAmount,
    String? initialUnit,
  }) async {
    if (!mounted) return null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: isDark
          ? Colors.black.withValues(alpha: 0.7)
          : AppTheme.lightTextColor.withValues(alpha: 0.5),
      builder: (context) => FoodServingAmountSheet(
        food: food,
        mealTitle: mealTitle,
        initialAmount: initialAmount,
        initialUnit: initialUnit,
      ),
    );
  }

  Future<void> _onInsightSuggestion(MealFoodSuggestion suggestion) async {
    final food = _allFoods.firstWhere(
      (f) => f.id == suggestion.foodId,
      orElse: () => MealLogUtils.createDefaultFood(suggestion.foodId),
    );
    if (food.id == 0) return;

    final mealTitle = _resolveMealTitle(preferred: suggestion.mealTitle);
    final result = await _pickFoodAmount(
      food: food,
      mealTitle: mealTitle,
      initialAmount: suggestion.amount,
      initialUnit: suggestion.unit,
    );
    if (result == null || !mounted) return;

    await _addFoodDirectly(
      food: result['food'] as Food? ?? food,
      amount: result['amount'] as double,
      unit: result['unit'] as String? ?? 'گرم',
      mealTitle: result['mealTitle'] as String? ?? mealTitle,
    );
  }

  Future<void> _ensureStandardMeals() async {
    if (_currentLog == null) return;

    final standardMeals = [
      'صبحانه',
      'میان‌وعده 1',
      'ناهار',
      'میان‌وعده 2',
      'شام',
      'میان‌وعده 3',
    ];

    bool hasChanges = false;
    for (final mealTitle in standardMeals) {
      final exists = _currentLog!.meals.any((m) => m.title == mealTitle);
      if (!exists) {
        _currentLog!.meals.add(FoodMealLog(title: mealTitle, foods: []));
        hasChanges = true;
      }
    }

    if (hasChanges) {
      SafeSetState.call(this, () {});
      await _foodLogService.saveLogLocal(_currentLog!);
      // سعی در sync به دیتابیس (اگر آنلاین باشیم)
      try {
        await _foodLogService.saveLog(_currentLog!, trackRanking: false);
      } catch (e) {
        // اگر آنلاین نبودیم، فقط local ذخیره شده
      }
    }
  }

  Future<void> _mapPlanToLogIfNeeded() async {
    if (_selectedPlan != null &&
        _selectedSession != null &&
        _currentLog != null) {
      final mappedLog = MealPlanMapper.mapPlanToLog(
        selectedPlan: _selectedPlan!,
        selectedSession: _selectedSession!,
        currentLog: _currentLog,
      );

      if (mappedLog != null) {
        SafeSetState.call(this, () {
          _currentLog = mappedLog;
        });
        // ذخیره log بعد از map کردن برنامه
        await _foodLogService.saveLogLocal(_currentLog!);
        // سعی در sync به دیتابیس (اگر آنلاین باشیم)
        try {
          await _foodLogService.saveLog(_currentLog!);
        } catch (e) {
          // اگر آنلاین نبودیم، فقط local ذخیره شده
        }
      }
    }
  }

  void _saveSessionLocal() {
    if (_selectedSession != null) {
      _foodLogService.saveLastSessionLocal(_selectedDate, _selectedSession!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: Theme.of(context).copyWith(
          scaffoldBackgroundColor: context.backgroundColor,
          appBarTheme: AppTheme.pageAppBarTheme(
            context,
            backgroundColor:
                isDark ? context.backgroundColor : Colors.transparent,
          ),
        ),
        child: DecoratedBox(
          decoration: context.pageDecoration,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: MealLogAppBar(
              selectedDate: _selectedDate,
              isFromMealPlan: widget.mealPlanId != null,
              preloadedFoodLogDates: _preloadedFoodLogDates,
              preloadedCaloriesByDate: _preloadedCaloriesByDate,
              onDateSelected: _applySelectedDate,
            ),
            body: LayoutBuilder(
              builder: (context, constraints) {
                  // استفاده از MediaQuery برای اندازه واقعی صفحه
                  final mediaQuery = MediaQuery.of(context);
                  final screenWidth = mediaQuery.size.width;
                  final screenHeight = mediaQuery.size.height;

                  // محاسبه responsive padding بر اساس اندازه واقعی
                  final horizontalPadding = screenWidth > 600
                      ? (screenWidth * 0.1).clamp(16.0, 40.0)
                      : (screenWidth * 0.04).clamp(12.0, 20.0);
                  final verticalPadding = (screenHeight * 0.012).clamp(
                    8.0,
                    16.0,
                  );

                  // محاسبه maxWidth برای محتوا (برای تبلت و دسکتاپ)
                  final maxContentWidth = screenWidth > 600
                      ? (screenWidth * 0.85).clamp(600.0, 800.0)
                      : screenWidth;

                  return Stack(
                    children: [
                      if (_isLoading)
                        Center(
                          child: CircularProgressIndicator(
                            color: AppTheme.goldColor,
                            strokeWidth: 3.w,
                          ),
                        )
                      else
                        SingleChildScrollView(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                            vertical: verticalPadding,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: maxContentWidth,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // بخش کالری شماری یا کادر مربی
                                  if (!_isLoading)
                                    _shouldShowTrainerCard()
                                        ? TrainerSupervisionCard(
                                            mealPlanId:
                                                widget.mealPlanId ??
                                                _activeMealPlanId ??
                                                '',
                                            selectedPlan: _selectedPlan,
                                            selectedSession: _selectedSession,
                                            onSessionSelected: (int session) {
                                              setState(() {
                                                _selectedSession = session;
                                              });
                                              _saveSessionLocal();
                                              _loadCurrentLog();
                                            },
                                          )
                                        : RepaintBoundary(
                                            child: DailyCalorieSummary(
                                              meals: _currentLog?.meals ?? [],
                                              allFoods: _allFoods,
                                              profileData: _profileData,
                                              barGuidance:
                                                  _mealInsight.barGuidance,
                                              referenceTime: _isTodaySelected
                                                  ? DateTime.now()
                                                  : _selectedDate,
                                              onEditGoal: _openNutritionGoal,
                                            ),
                                          ),
                                  if (!_isLoading)
                                    WaterIntakeStrip(
                                      date: _selectedDate,
                                      userId:
                                          _currentUserId ??
                                          (_profileData?['id'] as String?),
                                      targetMl:
                                          WaterLogService.targetMlFromProfile(
                                        _profileData,
                                      ),
                                    ),
                                  if (!_isLoading &&
                                      _isFreeLoggingMode &&
                                      _mealInsight.shouldShowInsightCard)
                                    MealInsightCard(
                                      insight: _mealInsight,
                                      onSuggestionTap: _onInsightSuggestion,
                                    ),
                                  // بخش خروج به کالری شماری آزاد (فقط وقتی از meal plan آمده)
                                  if (!_isLoading &&
                                      _shouldShowTrainerCard()) ...[
                                    SizedBox(height: 12.h),
                                    OutlinedButton.icon(
                                      onPressed: () async {
                                        // غیرفعال کردن active meal plan
                                        await _activeMealPlanService
                                            .clearActiveMealPlan();
                                        if (!context.mounted) return;
                                        unawaited(
                                          Navigator.pushReplacementNamed(
                                            context,
                                            '/meal-log',
                                          ),
                                        );
                                      },
                                      icon: Icon(
                                        LucideIcons.arrowLeft,
                                        size: 18.sp,
                                      ),
                                      label: Text(
                                        'خروج به کالری شماری آزاد',
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 14.sp,
                                        ),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTheme.goldColor,
                                        side: BorderSide(
                                          color: AppTheme.goldColor.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 16.w,
                                          vertical: 12.h,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12.r,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (!_isLoading) ...[
                                    SizedBox(height: 10.h),
                                    DateSeparatorWidget(
                                      selectedDate: _selectedDate,
                                      onTap: _openDatePicker,
                                      onPreviousDay: () => unawaited(
                                        _shiftSelectedDate(
                                          const Duration(days: -1),
                                        ),
                                      ),
                                      onNextDay: () => unawaited(
                                        _shiftSelectedDate(
                                          const Duration(days: 1),
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 8.h),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: _copyFromYesterday,
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.goldColor,
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 10.w,
                                            vertical: 4.h,
                                          ),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        icon: Icon(LucideIcons.copy, size: 14.sp),
                                        label: Text(
                                          'کپی وعده‌ها از دیروز',
                                          style: TextStyle(
                                            fontFamily: AppTheme.fontFamily,
                                            fontSize: 12.sp,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 6.h),
                                  ],
                                  RepaintBoundary(
                                    child: MealsListWidget(
                                      currentLog: _currentLog,
                                      allFoods: _allFoods,
                                      onAddFood: _addFoodToMeal,
                                      onEditAmount: _showEditAmountDialog,
                                      onFoodAction: _handleFoodAction,
                                      profileData: _profileData,
                                      highlightMealTitle:
                                          _mealInsight.highlightMealTitle,
                                    ),
                                  ),
                                  if (_currentLog?.supplements.isNotEmpty ??
                                      false) ...[
                                    SizedBox(height: 16.h),
                                    Text(
                                      'مکمل‌ها',
                                      style: TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        color: AppTheme.goldColor,
                                        fontSize: 18.sp,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(height: 8.h),
                                    ..._currentLog!.supplements
                                        .asMap()
                                        .entries
                                        .map(
                                          (entry) => Padding(
                                            padding: EdgeInsets.only(
                                              bottom: 8.h,
                                            ),
                                            child: SupplementCard(
                                              supplement: entry.value,
                                              index: entry.key,
                                              isFromPlan: true,
                                              followedPlan:
                                                  entry.value.followedPlan,
                                              onToggleFollowedPlan: (val) =>
                                                  unawaited(
                                                    _toggleSupplement(
                                                      entry.key,
                                                      val ?? false,
                                                    ),
                                                  ),
                                            ),
                                          ),
                                        ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ),
        ),
      ),
    );
  }

  Future<void> _toggleSupplement(int index, bool followed) async {
    final current = _currentLog;
    if (current == null) return;
    final updated = await _controller.toggleSupplementFollowed(
      currentLog: current,
      index: index,
      followed: followed,
    );
    if (!mounted) return;
    SafeSetState.call(this, () => _currentLog = updated);
  }

  Future<void> _copyFromYesterday() async {
    final yesterday = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    ).subtract(const Duration(days: 1));
    final sourceLog = await _foodLogService.getLogForDate(yesterday);
    if (!mounted) return;
    final consumedCount =
        sourceLog?.meals
            .expand((m) => m.foods)
            .where((f) => f.amount > 0)
            .length ??
        0;
    if (sourceLog == null || consumedCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('برای روز قبل هیچ وعده ثبت‌شده‌ای پیدا نشد'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: context.cardColor,
          title: Text(
            'کپی وعده‌ها از دیروز',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontWeight: FontWeight.w800,
              color: context.textColor,
            ),
          ),
          content: Text(
            'تعداد $consumedCount مورد غذایی ثبت‌شده از دیروز به برنامه امروز اضافه می‌شود. ادامه می‌دهید؟',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: context.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('کپی کن'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final targetLog =
        _currentLog ??
        FoodLog(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: _currentUserId ?? '',
          logDate: _selectedDate,
          meals: [],
          supplements: [],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
    final res = await _controller.copyFromLog(
      currentLog: targetLog,
      sourceLog: sourceLog,
    );
    if (!mounted) return;
    SafeSetState.call(this, () => _currentLog = res.log);
    _afterLogUpdated();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${res.copiedCount} مورد از دیروز با موفقیت کپی شد'),
        backgroundColor: AppTheme.successColor,
      ),
    );
  }

  Future<void> _shiftSelectedDate(Duration delta) async {
    final next = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    ).add(delta);
    await _applySelectedDate(next);
  }

  Future<void> _applySelectedDate(DateTime date) async {
    final token = ++_dateLoadToken;
    await _controller.flushPendingSaves();
    await _foodLogService.syncAllLocalLogsToDatabase();
    if (!mounted || token != _dateLoadToken) return;
    SafeSetState.call(this, () {
      _selectedDate = date;
    });
    if (widget.mealPlanId != null || _selectedPlan != null) {
      await _loadMealPlanIfNeeded();
    }
    if (!mounted || token != _dateLoadToken) return;
    await _loadCurrentLog();
  }

  Future<void> _openDatePicker() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showDialog<void>(
      context: context,
      barrierColor: isDark
          ? Colors.black.withValues(alpha: 0.7)
          : AppTheme.lightTextColor.withValues(alpha: 0.5),
      builder: (context) => PersianFoodLogDatePickerDialog(
        selectedDate: _selectedDate,
        onDateSelected: _applySelectedDate,
        preloadedFoodLogDates: _preloadedFoodLogDates,
        preloadedCaloriesByDate: _preloadedCaloriesByDate,
      ),
    );
  }

  Future<void> _addFoodToMeal(String mealTitle) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final result =
        await WidgetSafetyUtils.safeShowModalBottomSheet<Map<String, dynamic>>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          barrierColor: isDark
              ? Colors.black.withValues(alpha: 0.7)
              : AppTheme.lightTextColor.withValues(alpha: 0.5),
          builder: (context) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: AddFoodScreen(foods: _allFoods, initialMealTitle: mealTitle),
          ),
          enableDrag: false,
        );
    if (result != null) {
      // Initialize log if it doesn't exist (سریع: اول auth، بعد در پس‌زمینه sync)
      if (_currentLog == null) {
        final userId = _currentUserId ?? '';
        final newLog = FoodLog(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: userId,
          logDate: _selectedDate,
          meals: [],
          supplements: [],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        WidgetSafetyUtils.safeSetState(this, () {
          _currentLog = newLog;
        });
        unawaited(_foodLogService.saveLogLocal(newLog));
        unawaited(
          _foodLogService
              .saveLog(newLog, trackRanking: false)
              .catchError((_) {}),
        );
      }

      // Get meal title from result or use the original
      final selectedMealTitle = result['mealTitle'] as String? ?? mealTitle;

      // Ensure meal exists before adding food
      final mealExists = _currentLog!.meals.any(
        (meal) => meal.title == selectedMealTitle,
      );
      if (!mealExists) {
        SafeSetState.call(this, () {
          // Create meal directly with the exact title
          _currentLog!.meals.add(
            FoodMealLog(title: selectedMealTitle, foods: []),
          );
          _foodLogService.saveLogLocal(_currentLog!);
        });
      }

      final food = result['food'] as Food;
      if (!_allFoods.any((f) => f.id == food.id)) {
        _allFoods = [food, ..._allFoods];
      }
      final amount = result['amount'] as double;
      final unit = result['unit'] as String? ?? 'گرم';
      final updatedLog = await _controller.addFoodToMeal(
        currentLog: _currentLog!,
        mealTitle: selectedMealTitle,
        food: food,
        amount: amount,
        unit: unit,
      );
      SafeSetState.call(this, () {
        _currentLog = updatedLog;
      });
      _afterLogUpdated();
    }
  }

  Future<void> _removeFoodFromMeal(
    FoodLogItem foodItem,
    String mealTitle,
  ) async {
    if (_currentLog != null) {
      final updatedLog = await _controller.removeFoodFromMeal(
        currentLog: _currentLog!,
        foodItem: foodItem,
        mealTitle: mealTitle,
      );
      SafeSetState.call(this, () {
        _currentLog = updatedLog;
      });
      _afterLogUpdated();
    }
  }

  Future<void> _showEditAmountDialog(
    FoodLogItem foodItem,
    String mealTitle,
  ) async {
    // جلوگیری از باز شدن کیبورد سیستم — فوکوس را بردار تا فقط کیبورد عددی خودمان دیده شود
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => AmountKeypadSheet(foodItem: foodItem),
    );

    if (result != null && _currentLog != null) {
      final updatedLog = await _controller.updateFoodAmount(
        currentLog: _currentLog!,
        foodItem: foodItem,
        mealTitle: mealTitle,
        newAmount: result['amount'] as double,
        unit: result['unit'] as String?,
      );
      SafeSetState.call(this, () {
        _currentLog = updatedLog;
      });
      _afterLogUpdated();
    }
  }

  Future<void> _handleFoodAction(
    String action,
    FoodLogItem foodItem,
    String mealTitle,
  ) async {
    if (_currentLog == null) return;

    switch (action) {
      case 'complete':
        final updatedLog = await _controller.markFoodAsComplete(
          currentLog: _currentLog!,
          foodItem: foodItem,
          mealTitle: mealTitle,
        );
        SafeSetState.call(this, () {
          _currentLog = updatedLog;
        });
        _afterLogUpdated();
      case 'substitute':
        unawaited(_showSubstituteFoodDialog(foodItem, mealTitle));
      case 'delete':
        unawaited(_removeFoodFromMeal(foodItem, mealTitle));
    }
  }

  Future<void> _showSubstituteFoodDialog(
    FoodLogItem foodItem,
    String mealTitle,
  ) async {
    final alternatives = foodItem.alternatives ?? [];
    if (alternatives.isEmpty) return;

    final selected =
        await WidgetSafetyUtils.safeShowDialog<Map<String, dynamic>>(
          context: context,
          builder: (context) =>
              SubstituteFoodDialog(foodItem: foodItem, allFoods: _allFoods),
        );

    if (selected != null && _currentLog != null) {
      final updatedLog = await _controller.substituteFood(
        currentLog: _currentLog!,
        foodItem: foodItem,
        mealTitle: mealTitle,
        selectedAlternative: selected,
      );
      SafeSetState.call(this, () {
        _currentLog = updatedLog;
      });
      _afterLogUpdated();
    }
  }
}
