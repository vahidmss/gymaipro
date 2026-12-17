import 'package:gymaipro/meal_log/models/food_meal_log.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/meal_log/utils/meal_nutrition_targets.dart';
import 'package:gymaipro/models/food.dart';

enum MealInsightTone { info, success, warning, tip }

class MealFoodSuggestion {
  const MealFoodSuggestion({
    required this.foodId,
    required this.label,
    this.mealTitle,
    this.amount,
    this.unit = 'گرم',
  });

  final int foodId;
  final String label;
  final String? mealTitle;
  final double? amount;
  final String unit;
}

class MealCalorieBarGuidance {
  const MealCalorieBarGuidance({
    required this.message,
    required this.tone,
  });

  final String message;
  final MealInsightTone tone;

  static const empty = MealCalorieBarGuidance(
    message: '',
    tone: MealInsightTone.info,
  );

  bool get hasContent => message.isNotEmpty;
}

class MealInsightResult {
  const MealInsightResult({
    required this.message,
    required this.tone,
    this.barGuidance = MealCalorieBarGuidance.empty,
    this.streakDays = 0,
    this.suggestions = const [],
    this.highlightMealTitle,
  });

  final String message;
  final MealInsightTone tone;
  final MealCalorieBarGuidance barGuidance;
  final int streakDays;
  final List<MealFoodSuggestion> suggestions;
  final String? highlightMealTitle;

  static const empty = MealInsightResult(
    message: '',
    tone: MealInsightTone.info,
  );

  bool get hasContent => message.isNotEmpty;

  /// Card body text — empty when bar guidance already covers the same facts.
  String get cardMessage =>
      hasDistinctCardMessage ? message : '';

  bool get hasDistinctCardMessage =>
      hasContent &&
      (!barGuidance.hasContent ||
          !MealInsightEngine.messagesAreRedundant(message, barGuidance.message));

  /// Show insight card only when there is a distinct message or food chips.
  bool get shouldShowInsightCard =>
      suggestions.isNotEmpty || hasDistinctCardMessage;
}

/// Rule-based coaching for the daily meal log — sync, no network.
class MealInsightEngine {
  static const _defaultMeals = [
    'صبحانه',
    'میان‌وعده 1',
    'ناهار',
    'میان‌وعده 2',
    'شام',
    'میان‌وعده 3',
  ];

  static MealInsightResult analyze({
    required List<FoodMealLog> meals,
    required List<Food> allFoods,
    required Map<String, dynamic>? profileData,
    required Map<DateTime, bool> loggedDates,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    if (!_isSameDay(now, DateTime.now())) {
      return _analyzeHistoricalDay(
        day: now,
        meals: meals,
        allFoods: allFoods,
        profileData: profileData,
      );
    }

    final totals = MealLogUtils.calculateTotals(meals, allFoods);
    final targets = MealNutritionTargets.fromProfile(profileData);
    final streak = computeStreak(loggedDates, anchor: now);

    final consumedCalories = totals['calories'] ?? 0;
    final consumedProtein = totals['protein'] ?? 0;
    final proteinGap = targets.proteinTarget - consumedProtein;
    final calorieGap = targets.calorieTarget - consumedCalories;
    final loggedFoodCount = _countLoggedFoods(meals);
    final nextMeal = suggestedMealForHour(now.hour);
    final nextMealLogged = _mealHasLoggedFood(meals, nextMeal);

    final barGuidance = _buildBarGuidance(
      targets: targets,
      consumedCalories: consumedCalories,
      consumedProtein: consumedProtein,
      proteinGap: proteinGap,
      calorieGap: calorieGap,
      loggedFoodCount: loggedFoodCount,
      nextMeal: nextMeal,
      nextMealLogged: nextMealLogged,
      referenceTime: now,
    );

    // امروز هنوز خالیه — پیام مفید در barGuidance؛ کارت فقط پیشنهاد سریع
    if (loggedFoodCount == 0) {
      return MealInsightResult(
        message: '',
        tone: streak > 1 ? MealInsightTone.success : MealInsightTone.tip,
        barGuidance: barGuidance,
        streakDays: streak,
        highlightMealTitle: nextMeal,
        suggestions: _suggestFoods(
          allFoods: allFoods,
          meals: meals,
          preferProtein: true,
          mealTitle: nextMeal,
          limit: 3,
        ),
      );
    }

    // از حد کالری گذشته
    if (consumedCalories > targets.calorieTarget * 1.08) {
      final word = targets.hasActiveGoal ? 'هدف' : 'نیاز روزانه';
      return MealInsightResult(
        message:
            'امروز کمی بیشتر از $word دریافت کرده‌اید؛ می‌توانید وعده بعدی یا فردا را سبک‌تر تنظیم کنید.',
        tone: MealInsightTone.warning,
        barGuidance: barGuidance,
        streakDays: streak,
      );
    }

    // کمبود پروتئین بعدازظهر
    if (proteinGap > 25 && now.hour >= 14) {
      final targetMeal = !nextMealLogged ? nextMeal : 'وعده بعدی';
      final suggestions = _suggestFoods(
        allFoods: allFoods,
        meals: meals,
        preferProtein: true,
        mealTitle: !nextMealLogged ? nextMeal : null,
        limit: 3,
      );
      return MealInsightResult(
        message:
            'پروتئین امروز شما ${proteinGap.round()} گرم کمتر از هدف است؛ برای $targetMeal یک گزینه پروتئینی اضافه کنید.',
        tone: MealInsightTone.info,
        barGuidance: barGuidance,
        streakDays: streak,
        highlightMealTitle: !nextMealLogged ? nextMeal : null,
        suggestions: suggestions,
      );
    }

    // وعده بعدی هنوز ثبت نشده: کارت فقط پیشنهاد، وضعیت در bar
    if (!nextMealLogged && now.hour >= 7 && now.hour <= 22) {
      return MealInsightResult(
        message: proteinGap > 20
            ? 'پروتئین ${proteinGap.round()} گرم کمتر از هدف است؛ برای $nextMeal گزینه پروتئینی انتخاب کنید.'
            : '',
        tone: MealInsightTone.tip,
        barGuidance: barGuidance,
        streakDays: streak,
        highlightMealTitle: nextMeal,
        suggestions: _suggestFoods(
          allFoods: allFoods,
          meals: meals,
          preferProtein: proteinGap > 10,
          mealTitle: nextMeal,
          limit: 3,
        ),
      );
    }

    // نزدیک مرجع و پروتئین هم خوب
    if (calorieGap > 0 &&
        calorieGap < targets.calorieTarget * 0.15 &&
        proteinGap <= 15) {
      return MealInsightResult(
        message: streak > 1
            ? '$streak روز متوالی ثبت منظم داشته‌اید و امروز هم در محدوده هدف هستید.'
            : 'نزدیک نیاز روزانه خود هستید؛ همین روند را ادامه دهید.',
        tone: MealInsightTone.success,
        barGuidance: barGuidance,
        streakDays: streak,
      );
    }

    // پروتئین خوب، هنوز کالری جا دارد
    if (proteinGap <= 10 && calorieGap > targets.calorieTarget * 0.2) {
      return MealInsightResult(
        message:
            'پروتئین در محدوده مناسب است و ${calorieGap.round()} کالری باقی‌مانده دارید.',
        tone: MealInsightTone.success,
        barGuidance: barGuidance,
        streakDays: streak,
      );
    }

    return MealInsightResult(
      message: streak > 2
          ? '$streak روز متوالی ثبت تغذیه داشته‌اید؛ عادت پایدار در حال شکل‌گیری است.'
          : 'هر وعده‌ای که ثبت می‌کنید یک قدم به هدفتان نزدیک‌تر می‌شوید.',
      tone: MealInsightTone.info,
      barGuidance: barGuidance,
      streakDays: streak,
    );
  }

  static MealInsightResult _analyzeHistoricalDay({
    required DateTime day,
    required List<FoodMealLog> meals,
    required List<Food> allFoods,
    required Map<String, dynamic>? profileData,
  }) {
    final totals = MealLogUtils.calculateTotals(meals, allFoods);
    final targets = MealNutritionTargets.fromProfile(profileData);
    final consumedCalories = totals['calories'] ?? 0;
    final consumedProtein = totals['protein'] ?? 0;
    final proteinGap = targets.proteinTarget - consumedProtein;
    final calorieGap = targets.calorieTarget - consumedCalories;
    final loggedFoodCount = _countLoggedFoods(meals);

    final barGuidance = _buildHistoricalBarGuidance(
      targets: targets,
      consumedCalories: consumedCalories,
      consumedProtein: consumedProtein,
      proteinGap: proteinGap,
      calorieGap: calorieGap,
      loggedFoodCount: loggedFoodCount,
      isFuture: _isFutureDay(day),
      dayLabel: _historicalDayLabel(day),
    );

    return MealInsightResult(
      message: '',
      tone: barGuidance.tone,
      barGuidance: barGuidance,
    );
  }

  static String _historicalDayLabel(DateTime day) {
    if (_isFutureDay(day)) return 'این روز';
    if (_isYesterday(day)) return 'دیروز';
    return MealLogUtils.getPersianFormattedDate(day);
  }

  static bool _isYesterday(DateTime day) {
    final target = _dateOnly(day);
    final yesterday = _dateOnly(DateTime.now().subtract(const Duration(days: 1)));
    return target == yesterday;
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static bool _isFutureDay(DateTime day) {
    return _dateOnly(day).isAfter(_dateOnly(DateTime.now()));
  }

  /// True when card message repeats status facts already shown under the bar.
  static bool messagesAreRedundant(String card, String bar) {
    final c = card.trim();
    final b = bar.trim();
    if (c.isEmpty || b.isEmpty) return false;
    if (c == b) return true;

    const statusTokens = [
      'کالری مونده',
      'کالری تا',
      'گرم کمه',
      'گرم پروتئین',
      'پروتئین',
      '٪ مصرف',
      'نزدیک هدف',
      'نزدیک نیاز',
      'بیش از',
      'مصرف شده',
    ];
    final cStatus = statusTokens.any(c.contains);
    final bStatus = statusTokens.any(b.contains);
    if (cStatus && bStatus) return true;

    return false;
  }

  /// Compact, contextual hint shown directly under the calorie progress bar.
  static MealCalorieBarGuidance buildBarGuidance({
    required List<FoodMealLog> meals,
    required List<Food> allFoods,
    required Map<String, dynamic>? profileData,
    DateTime? referenceTime,
  }) {
    final now = referenceTime ?? DateTime.now();
    final totals = MealLogUtils.calculateTotals(meals, allFoods);
    final targets = MealNutritionTargets.fromProfile(profileData);
    final consumedCalories = totals['calories'] ?? 0;
    final consumedProtein = totals['protein'] ?? 0;
    final proteinGap = targets.proteinTarget - consumedProtein;
    final calorieGap = targets.calorieTarget - consumedCalories;
    final loggedFoodCount = _countLoggedFoods(meals);

    if (!_isSameDay(now, DateTime.now())) {
      return _buildHistoricalBarGuidance(
        targets: targets,
        consumedCalories: consumedCalories,
        consumedProtein: consumedProtein,
        proteinGap: proteinGap,
        calorieGap: calorieGap,
        loggedFoodCount: loggedFoodCount,
        isFuture: _isFutureDay(now),
        dayLabel: _historicalDayLabel(now),
      );
    }

    final nextMeal = suggestedMealForHour(now.hour);
    final nextMealLogged = _mealHasLoggedFood(meals, nextMeal);

    return _buildBarGuidance(
      targets: targets,
      consumedCalories: consumedCalories,
      consumedProtein: consumedProtein,
      proteinGap: proteinGap,
      calorieGap: calorieGap,
      loggedFoodCount: loggedFoodCount,
      nextMeal: nextMeal,
      nextMealLogged: nextMealLogged,
      referenceTime: now,
    );
  }

  static MealCalorieBarGuidance _buildBarGuidance({
    required MealNutritionTargets targets,
    required double consumedCalories,
    required double consumedProtein,
    required double proteinGap,
    required double calorieGap,
    required int loggedFoodCount,
    required String nextMeal,
    required bool nextMealLogged,
    required DateTime referenceTime,
  }) {
    final ref = targets.calorieTarget.round();
    final ceilingWord = targets.hasActiveGoal ? 'سقف روزانه' : 'نیاز روزانه';

    if (loggedFoodCount == 0) {
      final proteinGoal = targets.proteinTarget.round();
      return MealCalorieBarGuidance(
        message:
            '$ceilingWord $ref کالری · پروتئین حدود $proteinGoal گرم · با $nextMeal شروع کنید.',
        tone: MealInsightTone.tip,
      );
    }

    if (calorieGap < 0) {
      final over = (-calorieGap).round();
      return MealCalorieBarGuidance(
        message: '+$over کالری بیش از $ceilingWord؛ وعده بعدی را سبک‌تر تنظیم کنید.',
        tone: MealInsightTone.warning,
      );
    }

    if (proteinGap > 25 && referenceTime.hour >= 14) {
      final targetMeal = !nextMealLogged ? nextMeal : 'وعده بعدی';
      return MealCalorieBarGuidance(
        message:
            'پروتئین ${proteinGap.round()} گرم کمتر از هدف؛ برای $targetMeal گزینه پروتئینی اضافه کنید.',
        tone: MealInsightTone.info,
      );
    }

    final progress = targets.calorieTarget > 0
        ? consumedCalories / targets.calorieTarget
        : 0.0;

    if (progress >= 0.85 && calorieGap > 0) {
      return MealCalorieBarGuidance(
        message: 'از بودجه روزانه فقط ${calorieGap.round()} کالری باقی مانده است.',
        tone: MealInsightTone.info,
      );
    }

    if (progress >= 0.5 && calorieGap > 0) {
      return MealCalorieBarGuidance(
        message:
            '${calorieGap.round()} کالری باقی‌مانده · ${consumedProtein.round()} گرم پروتئین ثبت‌شده',
        tone: MealInsightTone.info,
      );
    }

    if (!nextMealLogged &&
        referenceTime.hour >= 7 &&
        referenceTime.hour <= 22) {
      return MealCalorieBarGuidance(
        message:
            '$nextMeal هنوز ثبت نشده است · ${calorieGap.round()} کالری باقی‌مانده.',
        tone: MealInsightTone.tip,
      );
    }

    if (calorieGap > targets.calorieTarget * 0.35) {
      return MealCalorieBarGuidance(
        message: '${calorieGap.round()} کالری از $ceilingWord باقی مانده است.',
        tone: MealInsightTone.info,
      );
    }

    return MealCalorieBarGuidance(
      message: '${calorieGap.round()} کالری از $ceilingWord باقی مانده است.',
      tone: MealInsightTone.info,
    );
  }

  static MealCalorieBarGuidance _buildHistoricalBarGuidance({
    required MealNutritionTargets targets,
    required double consumedCalories,
    required double consumedProtein,
    required double proteinGap,
    required double calorieGap,
    required int loggedFoodCount,
    required bool isFuture,
    required String dayLabel,
  }) {
    final ceilingWord = targets.hasActiveGoal ? 'سقف روزانه' : 'نیاز روزانه';

    if (loggedFoodCount == 0) {
      if (isFuture) {
        return MealCalorieBarGuidance(
          message: 'برای $dayLabel هنوز موردی ثبت نشده است.',
          tone: MealInsightTone.tip,
        );
      }
      return MealCalorieBarGuidance(
        message:
            '$dayLabel ثبت نشده است؛ در صورت نیاز می‌توانید وعده‌ها را اضافه کنید.',
        tone: MealInsightTone.info,
      );
    }

    if (calorieGap < 0) {
      final over = (-calorieGap).round();
      return MealCalorieBarGuidance(
        message:
            '$dayLabel: ${consumedCalories.round()} کالری · +$over بیش از $ceilingWord',
        tone: MealInsightTone.warning,
      );
    }

    final used = consumedCalories.round();
    final budget = targets.calorieTarget.round();

    if (proteinGap > 25) {
      return MealCalorieBarGuidance(
        message:
            '$dayLabel: $used از $budget · پروتئین ${proteinGap.round()} گرم کمتر از برآورد',
        tone: MealInsightTone.info,
      );
    }

    if (calorieGap <= targets.calorieTarget * 0.15) {
      return MealCalorieBarGuidance(
        message: '$dayLabel: $used از $budget کالری · نزدیک سقف',
        tone: MealInsightTone.info,
      );
    }

    return MealCalorieBarGuidance(
      message: '$dayLabel: $used از $budget کالری',
      tone: MealInsightTone.info,
    );
  }

  static String suggestedMealForHour(int hour) {
    if (hour >= 5 && hour < 10) return 'صبحانه';
    if (hour >= 10 && hour < 12) return 'میان‌وعده 1';
    if (hour >= 12 && hour < 15) return 'ناهار';
    if (hour >= 15 && hour < 17) return 'میان‌وعده 2';
    if (hour >= 17 && hour < 21) return 'شام';
    if (hour >= 21) return 'میان‌وعده 3';
    return 'صبحانه';
  }

  static int computeStreak(
    Map<DateTime, bool> loggedDates, {
    DateTime? anchor,
  }) {
    if (loggedDates.isEmpty) return 0;

    var cursor = _dateOnly(anchor ?? DateTime.now());
    if (!_hasLogOnDate(loggedDates, cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var streak = 0;
    while (_hasLogOnDate(loggedDates, cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static List<MealFoodSuggestion> _suggestFoods({
    required List<Food> allFoods,
    required List<FoodMealLog> meals,
    required bool preferProtein,
    required String? mealTitle,
    required int limit,
  }) {
    if (allFoods.isEmpty) return const [];

    final loggedIds = {
      for (final meal in meals)
        for (final item in meal.foods)
          if (item.amount > 0) item.foodId,
    };

    final candidates = allFoods.where((food) {
      if (loggedIds.contains(food.id)) return false;
      if (mealTitle != null && food.meta.mealTimes.isNotEmpty) {
        return food.meta.mealTimes.any(
          (t) => mealTitle.contains(t) || t.contains(mealTitle.split(' ').first),
        );
      }
      return true;
    }).toList();

    if (candidates.isEmpty) {
      candidates.addAll(
        allFoods.where((f) => !loggedIds.contains(f.id)).take(limit * 4),
      );
    }

    candidates.sort((a, b) {
      if (preferProtein) {
        return _proteinPer100(b).compareTo(_proteinPer100(a));
      }
      if (a.isFavorite != b.isFavorite) {
        return a.isFavorite ? -1 : 1;
      }
      return b.likes.compareTo(a.likes);
    });

    return candidates.take(limit).map((food) {
      return MealFoodSuggestion(
        foodId: food.id,
        label: food.displayTitle,
        mealTitle: mealTitle,
        amount: 100,
      );
    }).toList();
  }

  static double _proteinPer100(Food food) =>
      double.tryParse(food.nutrition.protein.replaceAll(',', '.')) ?? 0;

  static int _countLoggedFoods(List<FoodMealLog> meals) {
    var count = 0;
    for (final meal in meals) {
      for (final item in meal.foods) {
        if (item.amount > 0) count++;
      }
    }
    return count;
  }

  static bool _mealHasLoggedFood(List<FoodMealLog> meals, String title) {
    for (final meal in meals) {
      if (meal.title != title) continue;
      return meal.foods.any((item) => item.amount > 0);
    }
    return false;
  }

  static bool _hasLogOnDate(Map<DateTime, bool> dates, DateTime day) {
    final target = _dateOnly(day);
    for (final entry in dates.entries) {
      if (entry.value != true) continue;
      final key = _dateOnly(entry.key);
      if (key == target) return true;
    }
    return false;
  }

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool isStandardMealTitle(String title) =>
      _defaultMeals.contains(title) ||
      title.startsWith('میان‌وعده');
}
