import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/ai/entitlement/coach_capability.dart';
import 'package:gymaipro/ai/entitlement/coach_subscription_plan.dart';
import 'package:gymaipro/ai/entitlement/subscription_capability_map.dart';
import 'package:gymaipro/ai/entity/entity_extractor.dart';
import 'package:gymaipro/ai/entity/entity_type.dart';
import 'package:gymaipro/ai/exercise/ai_exercise_muscle_normalizer.dart';
import 'package:gymaipro/ai/exercise/models/exercise_intelligence_query.dart';
import 'package:gymaipro/ai/exercise/models/exercise_profile_mapper.dart';
import 'package:gymaipro/ai/exercise/safety/exercise_safety_engine.dart';
import 'package:gymaipro/ai/knowledge/workout_science.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_catalog_curator.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_muscle_tags.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_program_validator.dart';
import 'package:gymaipro/ai/workout/models/workout_day.dart';
import 'package:gymaipro/ai/workout/models/workout_exercise.dart';
import 'package:gymaipro/ai/workout/models/workout_program.dart';
import 'package:gymaipro/ai/workout/models/workout_set.dart';
import 'package:gymaipro/ai/workout/models/workout_week.dart';
import 'package:gymaipro/meal_log/utils/meal_nutrition_targets.dart';
import 'package:gymaipro/models/exercise.dart';

Exercise _exercise({
  required int id,
  required String name,
  required String mainMuscle,
  String equipment = 'بدون تجهیزات',
  String difficulty = 'متوسط',
}) {
  return Exercise(
    id: id,
    title: name,
    name: name,
    mainMuscle: mainMuscle,
    secondaryMuscles: '',
    tips: const <String>[],
    videoUrl: '',
    imageUrl: '',
    otherNames: const <String>[],
    content: '',
    difficulty: difficulty,
    equipment: equipment,
    exerciseType: 'قدرتی',
    estimatedDuration: 0,
    targetArea: '',
    tags: const <String>[],
    detailedDescription: '',
  );
}

void main() {
  group('Wave B — Sports-Science & Safety Regressions', () {
    test('muscleBucket never misclassifies shoulder_lateral, hamstrings, or triceps as back', () {
      expect(WorkoutScience.muscleBucket('shoulder_lateral'), MuscleBucket.shoulders);
      expect(WorkoutScience.muscleBucket('پشت پا'), MuscleBucket.hamstrings);
      expect(WorkoutScience.muscleBucket('پشت بازو'), MuscleBucket.triceps);
      expect(WorkoutScience.muscleBucket('پشت‌بازو'), MuscleBucket.triceps);
      expect(WorkoutScience.muscleBucket('back_lat'), MuscleBucket.back);
    });

    test('fatLoss preserves compound rest >= 120s and reduces weekly MRV vs hypertrophy', () {
      expect(WorkoutScience.compoundRestSeconds(TrainingGoal.fatLoss), 120);
      expect(WorkoutScience.muscleFrequencyForDays(3), 2);

      final cutBand = WorkoutScience.weeklySetBand(
        goal: TrainingGoal.fatLoss,
        experience: 'متوسط',
        bucket: MuscleBucket.chest,
      );
      final bulkBand = WorkoutScience.weeklySetBand(
        goal: TrainingGoal.hypertrophy,
        experience: 'متوسط',
        bucket: MuscleBucket.chest,
      );
      expect(cutBand.target, lessThan(bulkBand.target));
      expect(cutBand.max, lessThan(bulkBand.max));
    });

    test('catalog curator rejects mislabeled gym machines for bodyweight-only users', () {
      final catalog = <Exercise>[
        _exercise(id: 1, name: 'پرس پا دستگاه', mainMuscle: 'quads', equipment: 'بدون تجهیزات'),
        _exercise(id: 2, name: 'شنا سوئدی', mainMuscle: 'chest', equipment: 'بدون تجهیزات'),
        _exercise(id: 3, name: 'اسکوات وزن بدن', mainMuscle: 'quads', equipment: 'بدون تجهیزات'),
      ];

      final curated = LlmWorkoutCatalogCurator.curate(
        catalog,
        equipment: const <String>['بدون تجهیزات'],
      );
      expect(curated.map((e) => e.id), containsAll(<int>[2, 3]));
      expect(curated.map((e) => e.id), isNot(contains(1)));
      expect(AiExerciseMuscleNormalizer.looksLikeGymMachineOrCable('پرس پا دستگاه'), isTrue);
      expect(AiExerciseMuscleNormalizer.looksLikeGymMachineOrCable('شنا سوئدی'), isFalse);
    });

    test('upper day validator rejects lower-body exercises', () {
      expect(LlmWorkoutMuscleTags.isUpperOk('chest'), isTrue);
      expect(LlmWorkoutMuscleTags.isUpperForeign('quads'), isTrue);

      final program = WorkoutProgram(
        id: 'p1',
        name: 'بالاتنه پایین‌تنه',
        goal: TrainingGoal.hypertrophy,
        experienceLevel: 'متوسط',
        daysPerWeek: 2,
        weeks: <WorkoutWeek>[
          WorkoutWeek(
            id: 'w1',
            weekIndex: 0,
            days: <WorkoutDay>[
              WorkoutDay(
                id: 'd1',
                dayIndex: 0,
                label: 'روز ۱ — بالاتنه ۱',
                exercises: <WorkoutExercise>[
                  for (var i = 1; i <= 4; i++)
                    WorkoutExercise(
                      id: 'e$i',
                      catalogExerciseId: i,
                      name: 'پرس سینه $i',
                      primaryMuscle: 'chest',
                      order: i,
                      sets: const <WorkoutSet>[
                        WorkoutSet(id: 's1', order: 0, type: WorkoutSetType.reps, reps: 10),
                        WorkoutSet(id: 's2', order: 1, type: WorkoutSetType.reps, reps: 10),
                        WorkoutSet(id: 's3', order: 2, type: WorkoutSetType.reps, reps: 10),
                      ],
                    ),
                  const WorkoutExercise(
                    id: 'e5',
                    catalogExerciseId: 5,
                    name: 'اسکوات هالتر',
                    primaryMuscle: 'quads',
                    order: 5,
                    sets: <WorkoutSet>[
                      WorkoutSet(id: 's4', order: 0, type: WorkoutSetType.reps, reps: 10),
                    ],
                  ),
                ],
              ),
              WorkoutDay(
                id: 'd2',
                dayIndex: 1,
                label: 'روز ۲ — پایین‌تنه ۱',
                exercises: <WorkoutExercise>[
                  for (var i = 6; i <= 10; i++)
                    WorkoutExercise(
                      id: 'e$i',
                      catalogExerciseId: i,
                      name: 'اسکوات $i',
                      primaryMuscle: 'quads',
                      order: i,
                      sets: const <WorkoutSet>[
                        WorkoutSet(id: 's5', order: 0, type: WorkoutSetType.reps, reps: 10),
                        WorkoutSet(id: 's6', order: 1, type: WorkoutSetType.reps, reps: 10),
                        WorkoutSet(id: 's7', order: 2, type: WorkoutSetType.reps, reps: 10),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      final issues = LlmWorkoutProgramValidator.validate(
        program,
        allowedExerciseIds: {for (var i = 1; i <= 10; i++) i},
        expectedDaysPerWeek: 2,
      );
      expect(issues.join(' | '), contains('بالاتنه'));
    });

    test('ExerciseSafetyEngine protects L4-L5 spine and keeps face pull safe for shoulder', () {
      const mapper = ExerciseProfileMapper();
      const safety = ExerciseSafetyEngine();

      final bentRow = mapper.fromExercise(
        _exercise(id: 10, name: 'زیربغل خم هالتر', mainMuscle: 'back_lat', equipment: 'هالتر'),
      );
      final backQuery = const ExerciseIntelligenceQuery(
        availableEquipment: <String>['هالتر'],
        limitations: <String>['دیسک کمر'],
      );
      expect(safety.evaluate(exercise: bentRow, query: backQuery).isSafe, isFalse);

      final facePull = mapper.fromExercise(
        _exercise(id: 11, name: 'فیس پول سیم‌کش', mainMuscle: 'shoulder_posterior', equipment: 'کابل'),
      );
      final shoulderQuery = const ExerciseIntelligenceQuery(
        availableEquipment: <String>['کابل'],
        limitations: <String>['درد شانه'],
      );
      expect(safety.evaluate(exercise: facePull, query: shoulderQuery).isSafe, isTrue);
    });
  });

  group('Wave C & D — Entity Integrity, Macro Math & Entitlement Regressions', () {
    test('EntityExtractor does not corrupt gender or age from Persian substrings', () {
      const extractor = EntityExtractor();
      final result = extractor.extract('وزنم ۸۲ کیلوئه و ۲ سال تمرین کردم میخوام سیم‌کش بزنم');

      final genders = result.entities.where((e) => e.type == EntityType.gender);
      final ages = result.entities.where((e) => e.type == EntityType.age);
      final bands = result.entities.where(
        (e) => e.type == EntityType.equipment && e.value == 'resistance_band',
      );
      expect(genders, isEmpty);
      expect(ages, isEmpty);
      expect(bands, isEmpty);
    });

    test('MealNutritionTargets macros sum to exact calorieTarget and cap clinical obesity protein', () {
      final targets = MealNutritionTargets.fromProfile(<String, dynamic>{
        'height': 175,
        'weight': 130,
        'gender': 'male',
        'birth_date': '1992-01-01',
        'activity_level': 'light',
        'nutrition_goal_mode': 'lose',
        'calorie_goal_kcal': 2100,
      });

      final macroKcal =
          targets.proteinTarget * 4 + targets.carbsTarget * 4 + targets.fatTarget * 9;
      expect(macroKcal, closeTo(targets.calorieTarget, 1.0));
      expect(targets.proteinTarget, lessThan(215));
    });

    test('coachPro subscription includes analyzeProgress capability', () {
      expect(
        SubscriptionCapabilityMap.capabilities[CoachSubscriptionPlan.coachPro],
        contains(CoachCapability.analyzeProgress),
      );
    });
  });
}
