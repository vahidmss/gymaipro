import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/meal_log/models/food_log.dart';
import 'package:gymaipro/meal_log/models/logged_supplement.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/meal_log/utils/meal_plan_mapper.dart';
import 'package:gymaipro/models/meal_plan.dart';
import 'package:gymaipro/my_club/models/athlete_hub_models.dart';
import 'package:gymaipro/my_club/screens/my_club_today_tab.dart';
import 'package:gymaipro/workout_log/models/workout_program_log.dart';

void main() {
  group('AthleteTodaySummary & Epley 1RM', () {
    test('parses summary payload and computes Epley 1RM accurately', () {
      final summary = AthleteTodaySummary.fromJson({
        'date': '2026-12-17',
        'streak_days': 9,
        'points': 420,
        'weekly_workout_days': 4,
        'total_workouts_30d': 16,
        'active_workout_program': {
          'id': 'wp-1',
          'title': 'برنامه قدرتی ۵ روزه',
          'sessions_count': 5,
          'is_expired': false,
        },
        'workout_today': {
          'has_logged': true,
          'sets_count': 12,
          'exercises_count': 4,
          'volume_kg': 3450,
        },
        'nutrition_today': {
          'calories': 1850,
          'protein': 142.5,
          'carbs': 190,
          'fat': 55,
          'target_calories': 2400,
          'target_protein': 170,
          'target_carbs': 260,
          'target_fat': 70,
          'logged_items_count': 6,
          'supplements_total': 2,
          'supplements_completed': 1,
        },
        'water_today': {'amount_ml': 1500, 'target_ml': 2500},
        'recent_prs': [
          {
            'exercise_id': 10,
            'exercise_name': 'پرس سینه هالتر',
            'max_weight_kg': 100,
            'max_reps': 6,
            'best_1rm_kg': 120,
            'best_volume_kg': 600,
            'best_date': '2026-12-16',
          },
        ],
      });

      expect(summary.streakDays, 9);
      expect(summary.activeWorkoutProgram?.title, 'برنامه قدرتی ۵ روزه');
      expect(summary.workoutToday.volumeKg, 3450);
      expect(summary.nutritionToday.supplementsCompleted, 1);
      expect(summary.waterToday.amountMl, 1500);
      expect(summary.recentPrs.single.best1RmKg, 120);
      expect(ExercisePrRecord.estimateEpley1Rm(90, 8), 114.0);
      expect(ExercisePrRecord.estimateEpley1Rm(100, 1), 100.0);
    });
  });

  group('MealPlanMapper & MealLogUtils fixes', () {
    test('preserves food unit and existing supplement followedPlan state', () {
      final now = DateTime(2026, 12, 17);
      final plan = MealPlan(
        id: 'plan-1',
        userId: 'u1',
        planName: 'برنامه غذایی',
        createdAt: now,
        updatedAt: now,
        days: [
          MealPlanDay(
            dayOfWeek: 2,
            items: [
              MealItem(
                mealType: 'breakfast',
                title: 'صبحانه',
                foods: const [
                  MealFood(foodId: 11, amount: 2, unit: 'اسکوپ'),
                ],
              ),
              SupplementEntry(
                name: 'کراتین',
                amount: 5,
                unit: 'گرم',
                time: 'بعد تمرین',
                supplementType: 'مکمل',
              ),
            ],
          ),
        ],
      );

      final existingLog = FoodLog(
        id: 'log-1',
        userId: 'u1',
        logDate: now,
        meals: [],
        supplements: [
          LoggedSupplement(
            name: 'کراتین',
            supplementType: 'مکمل',
            followedPlan: true,
          ),
        ],
        createdAt: now,
        updatedAt: now,
      );

      final mapped = MealPlanMapper.mapPlanToLog(
        selectedPlan: plan,
        selectedSession: 0, // index fallback when dayOfWeek is non-contiguous (2)
        currentLog: existingLog,
      );

      expect(mapped, isNotNull);
      final breakfast = mapped!.meals.firstWhere((m) => m.title == 'صبحانه');
      expect(breakfast.foods.single.unit, 'اسکوپ');
      expect(mapped.supplements.single.followedPlan, isTrue);
    });

    test('resolveFood returns id 0 sentinel for unknown foodId', () {
      final missing = MealLogUtils.resolveFood(const [], 99999);
      expect(missing.id, 0);
    });
  });

  group('ExerciseSetLog setType serialization', () {
    test('round-trips non-normal setType and omits normal default', () {
      final drop = ExerciseSetLog(
        reps: 12,
        weight: 60,
        setType: 'drop',
      );
      final json = drop.toJson();
      expect(json['set_type'], 'drop');
      expect(ExerciseSetLog.fromJson(json).setType, 'drop');

      final normal = ExerciseSetLog(reps: 10, weight: 80, setType: 'normal');
      expect(normal.toJson().containsKey('set_type'), isFalse);
    });
  });

  group('MyClubTodayTab widget test', () {
    testWidgets('renders Today Athlete Hub cards and triggers tab jump', (
      tester,
    ) async {
      int? jumpedTo;
      final mockSummary = AthleteTodaySummary.fromJson({
        'date': '2026-12-17',
        'streak_days': 5,
        'points': 120,
        'weekly_workout_days': 3,
        'total_workouts_30d': 10,
        'active_workout_program': {
          'id': 'wp-1',
          'title': 'فول‌بادی ۳ روزه',
          'sessions_count': 3,
          'is_expired': false,
        },
        'workout_today': {
          'has_logged': false,
          'sets_count': 0,
          'exercises_count': 0,
          'volume_kg': 0,
        },
        'nutrition_today': {
          'calories': 900,
          'protein': 70,
          'carbs': 90,
          'fat': 25,
          'target_calories': 2200,
          'target_protein': 150,
          'target_carbs': 240,
          'target_fat': 65,
          'logged_items_count': 3,
          'supplements_total': 1,
          'supplements_completed': 1,
        },
        'water_today': {'amount_ml': 1000, 'target_ml': 2500},
        'recent_prs': <Map<String, dynamic>>[],
      });

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: MyClubTodayTab(
                initialSummary: mockSummary,
                onJumpTab: (i) => jumpedTo = i,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('فول‌بادی ۳ روزه'), findsOneWidget);
      expect(find.text('شروع تمرین امروز'), findsOneWidget);
      expect(find.text('تمرین آزاد'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('برنامه‌ها'), 200);
      await tester.tap(find.text('برنامه‌ها'));
      await tester.pumpAndSettle();
      expect(jumpedTo, MyClubTabs.programs);
    });
  });
}
