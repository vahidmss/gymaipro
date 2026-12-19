import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/meal_log/models/food_log.dart';
import 'package:gymaipro/meal_log/models/food_log_item.dart';
import 'package:gymaipro/meal_log/models/food_meal_log.dart';
import 'package:gymaipro/meal_log/utils/meal_plan_mapper.dart';
import 'package:gymaipro/models/meal_plan.dart';

void main() {
  test('mapPlanToLog preserves followed/substituted plan items even when amount is 0', () {
    final substituted = FoodLogItem(
      foodId: 102,
      amount: 0,
      mealPlanId: 'plan-1',
      followedPlan: true,
      alternatives: const [
        {'food_id': 101, 'amount': 200.0},
      ],
    );
    final now = DateTime(2026, 12, 19);
    final currentLog = FoodLog(
      id: 'log-1',
      userId: 'u1',
      logDate: now,
      meals: [
        FoodMealLog(title: 'ناهار', foods: [substituted]),
      ],
      supplements: const [],
      createdAt: now,
      updatedAt: now,
    );
    final plan = MealPlan(
      id: 'plan-1',
      userId: 'u1',
      planName: 'برنامه غذایی',
      createdAt: now,
      updatedAt: now,
      days: [
        MealPlanDay(
          dayOfWeek: 0,
          items: [
            MealItem(
              mealType: 'lunch',
              title: 'ناهار',
              foods: [
                MealFood(foodId: 101, amount: 200, unit: 'گرم'),
              ],
            ),
          ],
        ),
      ],
    );

    final mapped = MealPlanMapper.mapPlanToLog(
      selectedPlan: plan,
      selectedSession: 0,
      currentLog: currentLog,
    );
    expect(mapped, isNotNull);
    final lunch = mapped!.meals.firstWhere((m) => m.title == 'ناهار');
    expect(lunch.foods.any((f) => f.foodId == 102), isTrue);
  });
}
