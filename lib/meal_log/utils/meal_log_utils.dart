import 'package:flutter/material.dart';
import 'package:gymaipro/meal_log/models/food_log_item.dart';
import 'package:gymaipro/meal_log/models/food_meal_log.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/meal_log/utils/meal_nutrition_targets.dart';
import 'package:gymaipro/utils/food_amount_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

class MealLogUtils {
  // ... existing code ...

  /// Returns appropriate icon for meal type based on title
  static IconData getMealIcon(String title) {
    if (title.contains('صبحانه')) return LucideIcons.sunrise;
    if (title.contains('ناهار')) return LucideIcons.sun;
    if (title.contains('شام')) return LucideIcons.moon;
    if (title.contains('میان‌وعده')) return LucideIcons.coffee;
    return LucideIcons.utensils;
  }

  /// Returns appropriate image asset path for meal type based on title
  static String getMealImageAsset(String title) {
    if (title.contains('صبحانه')) return 'images/breakfast.png';
    if (title.contains('ناهار')) return 'images/lunch.png';
    if (title.contains('شام')) return 'images/dinner.png';
    if (title.contains('میان‌وعده')) return 'images/snack.png';
    return 'images/gymaifoodplaceholder.png';
  }

  /// Returns recommended calorie range for a meal type
  /// Returns a map with 'min' and 'max' keys
  static Map<String, int> getRecommendedCalorieRange(
    String mealTitle,
    double? dailyCalorieTarget,
  ) {
    // If daily target is available, calculate based on percentages
    if (dailyCalorieTarget != null && dailyCalorieTarget > 0) {
      if (mealTitle.contains('صبحانه')) {
        return {
          'min': (dailyCalorieTarget * 0.20).round(),
          'max': (dailyCalorieTarget * 0.25).round(),
        };
      } else if (mealTitle.contains('ناهار')) {
        return {
          'min': (dailyCalorieTarget * 0.30).round(),
          'max': (dailyCalorieTarget * 0.35).round(),
        };
      } else if (mealTitle.contains('شام')) {
        return {
          'min': (dailyCalorieTarget * 0.25).round(),
          'max': (dailyCalorieTarget * 0.30).round(),
        };
      } else if (mealTitle.contains('میان‌وعده')) {
        return {
          'min': (dailyCalorieTarget * 0.05).round(),
          'max': (dailyCalorieTarget * 0.10).round(),
        };
      }
    }

    // Default ranges (for 2000 calorie diet)
    if (mealTitle.contains('صبحانه')) {
      return {'min': 400, 'max': 500};
    } else if (mealTitle.contains('ناهار')) {
      return {'min': 600, 'max': 700};
    } else if (mealTitle.contains('شام')) {
      return {'min': 500, 'max': 600};
    } else if (mealTitle.contains('میان‌وعده')) {
      return {'min': 100, 'max': 200};
    }

    return {'min': 200, 'max': 300};
  }

  /// Calculates daily calorie reference from profile (TDEE + fitness goals).
  static double calculateDailyCalorieTarget(
    Map<String, dynamic>? profileData,
  ) {
    return MealNutritionTargets.dailyCalories(profileData);
  }

  // Persian date formatting helpers
  static String getPersianFormattedDate(DateTime date) {
    final jalali = Jalali.fromDateTime(date);
    final weekDay = getPersianWeekDay(jalali.weekDay);
    final monthName = getPersianMonthName(jalali.month);
    return '$weekDay ${jalali.day} $monthName';
  }

  static String getPersianWeekDay(int weekday) {
    const weekdays = [
      '',
      'شنبه',
      'یکشنبه',
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنج‌شنبه',
      'جمعه',
    ];
    return weekdays[weekday];
  }

  static Food resolveFood(List<Food> allFoods, int foodId) {
    for (final f in allFoods) {
      if (f.id == foodId) return f;
    }
    return createDefaultFood(0);
  }

  static Map<int, Food> indexFoods(List<Food> allFoods) {
    final map = <int, Food>{};
    for (final f in allFoods) {
      map[f.id] = f;
    }
    return map;
  }

  static Map<String, double> scaledItemNutrition(
    Food food,
    FoodLogItem item,
  ) {
    if (food.id == 0 || item.amount <= 0) {
      return const {};
    }
    return FoodAmountUtils.scaledNutrition(food, item.amount, item.unit);
  }

  // Nutrition calculation helpers (O(N) lookup, respects serving units)
  static Map<String, double> calculateTotals(
    List<FoodMealLog> meals,
    List<Food> allFoods, {
    bool extended = false,
    Map<int, Food>? foodsById,
  }) {
    final lookup = foodsById ?? indexFoods(allFoods);
    double totalCalories = 0;
    double totalProtein = 0;
    double totalCarbs = 0;
    double totalFat = 0;
    double totalFiber = 0;
    double totalSugar = 0;
    double totalSodium = 0;
    double totalSaturatedFat = 0;
    double totalPotassium = 0;

    for (final meal in meals) {
      for (final foodItem in meal.foods) {
        if (foodItem.amount <= 0) continue;
        final food = lookup[foodItem.foodId];
        if (food == null || food.id == 0) continue;

        final scaled = scaledItemNutrition(food, foodItem);
        totalCalories += scaled['calories'] ?? 0;
        totalProtein += scaled['protein'] ?? 0;
        totalCarbs += scaled['carbs'] ?? 0;
        totalFat += scaled['fat'] ?? 0;
        if (extended) {
          totalFiber += scaled['fiber'] ?? 0;
          totalSugar += scaled['sugar'] ?? 0;
          totalSodium += scaled['sodium'] ?? 0;
          totalSaturatedFat += scaled['saturatedFat'] ?? 0;
          totalPotassium += scaled['potassium'] ?? 0;
        }
      }
    }

    final result = <String, double>{
      'calories': totalCalories,
      'protein': totalProtein,
      'carbs': totalCarbs,
      'fat': totalFat,
    };
    if (extended) {
      result.addAll({
        'fiber': totalFiber,
        'sugar': totalSugar,
        'sodium': totalSodium,
        'saturatedFat': totalSaturatedFat,
        'potassium': totalPotassium,
      });
    }
    return result;
  }

  // Helper method to create default Food object
  static Food createDefaultFood(int id) {
    return Food(
      id: id,
      title: 'نامشخص',
      content: '',
      imageUrl: '',
      slug: '',
      date: DateTime.now(),
      modified: DateTime.now(),
      status: '',
      type: '',
      link: '',
      featuredMedia: 0,
      nutrition: FoodNutrition(
        protein: '0',
        calories: '0',
        carbohydrates: '0',
        fat: '0',
        saturatedFat: '0',
        fiber: '0',
        sugar: '0',
        cholesterol: '0',
        sodium: '0',
        potassium: '0',
      ),
      foodCategories: [],
      classList: [],
    );
  }

  // Persian number conversion
  static String convertToPersianNumbers(String text) {
    const persianNumbers = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    const englishNumbers = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

    String result = text;
    for (int i = 0; i < 10; i++) {
      result = result.replaceAll(englishNumbers[i], persianNumbers[i]);
    }
    return result;
  }

  // Persian month names
  static String getPersianMonthName(int month) {
    const months = [
      '',
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'تیر',
      'مرداد',
      'شهریور',
      'مهر',
      'آبان',
      'آذر',
      'دی',
      'بهمن',
      'اسفند',
    ];
    return months[month];
  }

}
