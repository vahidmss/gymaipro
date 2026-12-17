import 'dart:async';

import 'package:gymaipro/meal_log/models/food_log.dart';
import 'package:gymaipro/meal_log/models/food_log_item.dart';
import 'package:gymaipro/meal_log/models/food_meal_log.dart';
import 'package:gymaipro/meal_log/services/meal_log_service.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/core/backend_client.dart';

class MealLogController {
  final MealLogService _foodLogService = MealLogService();
  Future<void> _saveQueue = Future<void>.value();

  /// صف سریال ذخیره‌سازی تا ویرایش‌های پشت‌سرهم هیچ‌وقت همدیگر را بازنویسی نکنند
  Future<void> _enqueuePersist(FoodLog log) {
    final snapshot = FoodLog(
      id: log.id,
      userId: log.userId,
      logDate: log.logDate,
      meals: log.meals
          .map(
            (m) => FoodMealLog(
              title: m.title,
              foods: List<FoodLogItem>.from(m.foods),
              note: m.note,
            ),
          )
          .toList(),
      supplements: List.from(log.supplements),
      createdAt: log.createdAt,
      updatedAt: DateTime.now(),
    );
    final next = _saveQueue.then((_) async {
      await _foodLogService.saveLogLocal(snapshot);
      try {
        await _foodLogService.saveLog(snapshot);
      } catch (_) {
        // Offline / dirty flag is already handled inside MealLogService
      }
    });
    _saveQueue = next.catchError((_) {});
    return next;
  }

  Future<void> flushPendingSaves() async {
    try {
      await _saveQueue;
    } catch (_) {}
  }

  /// Adds a meal with specific type to the log
  FoodLog addMealWithType({
    required String mealType,
    required FoodLog? currentLog,
    required DateTime selectedDate,
  }) {
    final FoodLog log =
        currentLog ??
        FoodLog(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: GymBackend.instance.client.auth.currentUser?.id ?? '',
          logDate: selectedDate,
          meals: [],
          supplements: [],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

    if (mealType != 'میان‌وعده') {
      final exists = log.meals.any((meal) => meal.title == mealType);
      if (exists) return log;
    }

    int snackCount = 0;
    for (final meal in log.meals) {
      if (meal.title.startsWith('میان‌وعده')) {
        snackCount++;
      }
    }

    final title = mealType == 'میان‌وعده'
        ? 'میان‌وعده ${snackCount + 1}'
        : mealType;

    log.meals.add(FoodMealLog(title: title, foods: []));
    unawaited(_foodLogService.saveLogLocal(log));
    return log;
  }

  /// Adds food to a specific meal (creates meal if absent)
  Future<FoodLog> addFoodToMeal({
    required FoodLog currentLog,
    required String mealTitle,
    required Food food,
    required double amount,
    String unit = 'گرم',
  }) async {
    FoodMealLog? meal;
    for (final m in currentLog.meals) {
      if (m.title == mealTitle) {
        meal = m;
        break;
      }
    }
    if (meal == null) {
      meal = FoodMealLog(title: mealTitle, foods: []);
      currentLog.meals.add(meal);
    }

    meal.foods.add(
      FoodLogItem(foodId: food.id, amount: amount, unit: unit),
    );

    unawaited(_enqueuePersist(currentLog));
    return currentLog;
  }

  /// Removes food from a specific meal
  Future<FoodLog> removeFoodFromMeal({
    required FoodLog currentLog,
    required FoodLogItem foodItem,
    required String mealTitle,
  }) async {
    for (final m in currentLog.meals) {
      if (m.title == mealTitle) {
        m.foods.remove(foodItem);
        break;
      }
    }
    unawaited(_enqueuePersist(currentLog));
    return currentLog;
  }

  /// Updates food amount in a specific meal
  Future<FoodLog> updateFoodAmount({
    required FoodLog currentLog,
    required FoodLogItem foodItem,
    required String mealTitle,
    required double newAmount,
    String? unit,
  }) async {
    for (final meal in currentLog.meals) {
      if (meal.title == mealTitle) {
        final index = meal.foods.indexOf(foodItem);
        if (index != -1) {
          meal.foods[index] = foodItem.copyWith(
            amount: newAmount,
            unit: unit ?? foodItem.unit,
          );
        }
        break;
      }
    }

    unawaited(_enqueuePersist(currentLog));
    return currentLog;
  }

  /// Marks food as complete (sets amount to planned amount)
  Future<FoodLog> markFoodAsComplete({
    required FoodLog currentLog,
    required FoodLogItem foodItem,
    required String mealTitle,
  }) async {
    final plannedAmount = foodItem.plannedAmount ?? foodItem.amount;
    for (final meal in currentLog.meals) {
      if (meal.title == mealTitle) {
        final index = meal.foods.indexOf(foodItem);
        if (index != -1) {
          meal.foods[index] = FoodLogItem(
            foodId: foodItem.foodId,
            amount: plannedAmount,
            plannedAmount: foodItem.plannedAmount,
            mealPlanId: foodItem.mealPlanId,
            followedPlan: true,
            alternatives: foodItem.alternatives,
            unit: foodItem.unit,
          );
        }
        break;
      }
    }

    unawaited(_enqueuePersist(currentLog));
    return currentLog;
  }

  /// Substitutes food with an alternative (preserves unit accurately)
  Future<FoodLog> substituteFood({
    required FoodLog currentLog,
    required FoodLogItem foodItem,
    required String mealTitle,
    required Map<String, dynamic> selectedAlternative,
  }) async {
    for (final meal in currentLog.meals) {
      if (meal.title == mealTitle) {
        final index = meal.foods.indexOf(foodItem);
        if (index != -1) {
          final alternatives = foodItem.alternatives ?? [];
          final newAlternatives = List<Map<String, dynamic>>.from(alternatives);
          newAlternatives.removeWhere(
            (alt) => alt['food_id'] == selectedAlternative['food_id'],
          );
          newAlternatives.add({
            'food_id': foodItem.foodId,
            'amount': foodItem.plannedAmount ?? foodItem.amount,
            'unit': foodItem.unit,
          });

          final altUnit = selectedAlternative['unit']?.toString().trim();
          meal.foods[index] = FoodLogItem(
            foodId: selectedAlternative['food_id'] as int,
            amount: 0,
            plannedAmount:
                (selectedAlternative['amount'] as num?)?.toDouble() ?? 0.0,
            mealPlanId: foodItem.mealPlanId,
            alternatives: newAlternatives,
            unit: (altUnit != null && altUnit.isNotEmpty)
                ? altUnit
                : foodItem.unit,
          );
        }
        break;
      }
    }

    unawaited(_enqueuePersist(currentLog));
    return currentLog;
  }

  /// تیک زدن یا برداشتن تیک مصرف مکمل روزانه با ذخیره واقعی در سرور
  Future<FoodLog> toggleSupplementFollowed({
    required FoodLog currentLog,
    required int index,
    required bool followed,
  }) async {
    if (index < 0 || index >= currentLog.supplements.length) return currentLog;
    final updatedSupps = List.of(currentLog.supplements);
    updatedSupps[index] = updatedSupps[index].copyWith(followedPlan: followed);
    final updated = FoodLog(
      id: currentLog.id,
      userId: currentLog.userId,
      logDate: currentLog.logDate,
      meals: currentLog.meals,
      supplements: updatedSupps,
      createdAt: currentLog.createdAt,
      updatedAt: DateTime.now(),
    );
    unawaited(_enqueuePersist(updated));
    return updated;
  }

  /// کپی وعده‌ها از روز قبل (یا یک وعده خاص) به روز جاری — الگوی MacroFactor
  Future<({FoodLog log, int copiedCount})> copyFromLog({
    required FoodLog currentLog,
    required FoodLog sourceLog,
    String? onlyMealTitle,
  }) async {
    var copied = 0;
    for (final sourceMeal in sourceLog.meals) {
      if (onlyMealTitle != null && sourceMeal.title != onlyMealTitle) continue;
      final consumed = sourceMeal.foods.where((f) => f.amount > 0).toList();
      if (consumed.isEmpty) continue;

      FoodMealLog? targetMeal;
      for (final m in currentLog.meals) {
        if (m.title == sourceMeal.title) {
          targetMeal = m;
          break;
        }
      }
      if (targetMeal == null) {
        targetMeal = FoodMealLog(title: sourceMeal.title, foods: []);
        currentLog.meals.add(targetMeal);
      }

      for (final item in consumed) {
        targetMeal.foods.add(
          FoodLogItem(
            foodId: item.foodId,
            amount: item.amount,
            unit: item.unit,
          ),
        );
        copied++;
      }
    }

    if (copied > 0) {
      await _enqueuePersist(currentLog);
    }
    return (log: currentLog, copiedCount: copied);
  }
}
