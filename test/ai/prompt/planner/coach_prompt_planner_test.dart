import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/ai/context/coach_context.dart';
import 'package:gymaipro/ai/context/coach_context_metadata.dart';
import 'package:gymaipro/ai/context/coach_conversation_summary.dart';
import 'package:gymaipro/ai/context/intent_detector.dart';
import 'package:gymaipro/ai/entity/entity_match.dart';
import 'package:gymaipro/ai/entity/entity_type.dart';
import 'package:gymaipro/ai/memory/coach_memory.dart';
import 'package:gymaipro/ai/memory/memory_category.dart';
import 'package:gymaipro/ai/memory/memory_importance.dart';
import 'package:gymaipro/ai/memory/memory_source.dart';
import 'package:gymaipro/ai/pipeline/coach_pipeline_stage.dart';
import 'package:gymaipro/ai/prompt/planner/coach_prompt_planner.dart';
import 'package:gymaipro/ai/prompt/planner/coach_prompt_priority.dart';
import 'package:gymaipro/ai/prompt/planner/coach_prompt_section.dart';
import 'package:gymaipro/ai/prompt/planner/coach_prompt_validator.dart';
import 'package:gymaipro/ai/prompt/prompt_budget.dart';
import 'package:gymaipro/ai/prompt/prompt_metadata.dart';
import 'package:gymaipro/ai/prompt/prompt_package.dart';
import 'package:gymaipro/ai/prompt/prompt_package_renderer.dart';
import 'package:gymaipro/ai/prompt/prompt_personality.dart';
import 'package:gymaipro/ai/prompt/prompt_version.dart';
import 'package:gymaipro/services/weekly_muscle_heatmap_service.dart';
import 'package:gymaipro/workout_log/models/workout_program_log.dart';

void main() {
  final metadata = CoachContextMetadata(
    buildTime: DateTime(2026, 7, 12),
    sourceCount: 8,
    missingProviders: const {},
    confidence: 0.9,
    contextVersion: CoachContext.contextVersion,
  );

  CoachMemory memory(String key, MemoryImportance importance) {
    final now = DateTime(2026, 7, 12);
    return CoachMemory(
      key: key,
      value: 'value $key',
      category: MemoryCategory.goal,
      confidence: 0.8,
      importance: importance,
      source: MemorySource.user,
      createdAt: now,
      updatedAt: now,
      editable: true,
      userEditable: true,
      aiGenerated: false,
    );
  }

  CoachContext richContext() {
    return CoachContext(
      intent: AIIntent.workoutGeneration,
      metadata: metadata,
      profile: const <String, Object?>{'age': 30, 'weight': 80},
      goals: const <String>['muscle gain'],
      restrictions: const <String>['shoulder pain'],
      equipment: const <String>['dumbbells', 'pull-up bar'],
      activeProgram: const <String, Object?>{'name': 'Strength'},
      weeklyHeatmap: const WeeklyMuscleHeatmapResult(
        targets: <String, int>{'chest': 20, 'quads': 12},
        previousWeekTargets: <String, int>{'chest': 16},
        workoutDays: 4,
        sessionCount: 4,
        previousSessionCount: 3,
        hasHeatmapData: true,
        hasPreviousWeekData: true,
        balanceLine: 'balanced',
        weekTrendLine: 'up',
      ),
      memories: <CoachMemory>[
        memory('critical', MemoryImportance.critical),
        memory('high', MemoryImportance.high),
        memory('medium', MemoryImportance.medium),
        memory('low_1', MemoryImportance.low),
        memory('low_2', MemoryImportance.low),
      ],
      currentQuestion: 'Build me a workout plan for muscle gain.',
      conversationSummary: const CoachConversationSummary(
        summary:
            'User asked several follow-up questions about workouts, equipment, recovery, preferences, and progression.',
        messageCount: 12,
        placeholder: false,
      ),
    );
  }

  group('CoachPromptPlanner', () {
    const planner = CoachPromptPlanner();

    test('calculates prompt budget and remaining tokens', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: richContext()),
      );

      expect(plan.budget.maxTokens, PromptBudget.standard.maxTokens);
      expect(
        plan.budget.availablePromptTokens,
        PromptBudget.standard.availableInputTokens,
      );
      expect(plan.estimatedTokens, greaterThan(0));
      expect(
        plan.budget.remainingTokens,
        PromptBudget.standard.availableInputTokens - plan.estimatedTokens,
      );
    });

    test('sorts sections by priority', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: richContext()),
      );

      expect(plan.sections.first.priority, CoachPromptPriority.critical);
      final ranks = plan.sections
          .map((section) => section.priority.rank)
          .toList();
      expect(
        ranks,
        orderedEquals(List<int>.from(ranks)..sort((a, b) => b.compareTo(a))),
      );
    });

    test('compresses conversation before removals under tight budget', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          budget: const PromptBudget(
            maxTokens: 760,
            reservedResponseTokens: 200,
            maxEstimatedCost: 1,
          ),
        ),
      );

      expect(
        plan.compressedSections.map((section) => section.type),
        contains(CoachPromptSectionType.conversation),
      );
      expect(
        plan.trace.sectionTraces.any(
          (trace) =>
              trace.sectionId == 'conversation.summary' && trace.compressed,
        ),
        isTrue,
      );
    });

    test('removes heatmap before critical sections', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          budget: const PromptBudget(
            maxTokens: 760,
            reservedResponseTokens: 200,
            maxEstimatedCost: 1,
          ),
        ),
      );

      expect(
        plan.removedSections.map((section) => section.type),
        contains(CoachPromptSectionType.heatmap),
      );
      expect(
        plan.sections.map((section) => section.type),
        containsAll(<CoachPromptSectionType>[
          CoachPromptSectionType.system,
          CoachPromptSectionType.currentQuestion,
          CoachPromptSectionType.userCard,
        ]),
      );
      expect(
        plan.sections.any((s) => s.id == 'user.card' && !s.removed),
        isTrue,
      );
    });

    test('compresses workout history under tight budget', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          budget: const PromptBudget(
            maxTokens: 760,
            reservedResponseTokens: 200,
            maxEstimatedCost: 1,
          ),
        ),
      );

      expect(
        plan.compressedSections.map((section) => section.type),
        contains(CoachPromptSectionType.workout),
      );
    });

    test('keeps only most important memory items when compressed', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          budget: const PromptBudget(
            maxTokens: 720,
            reservedResponseTokens: 200,
            maxEstimatedCost: 1,
          ),
        ),
      );

      final memorySection = plan.sections.firstWhere(
        (section) => section.type == CoachPromptSectionType.memory,
      );
      expect(memorySection.compressed, isTrue);
      expect(memorySection.content, isA<List<Object?>>());
      expect(memorySection.content as List<Object?>, hasLength(3));
    });

    test('generates trace for selected and removed sections', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          budget: const PromptBudget(
            maxTokens: 760,
            reservedResponseTokens: 200,
            maxEstimatedCost: 1,
          ),
        ),
      );

      expect(plan.trace.sectionTraces, isNotEmpty);
      expect(plan.trace.sectionTraces.any((trace) => trace.removed), isTrue);
    });

    test('adds entities section when normalizedEntities are present', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          normalizedEntities: const <NormalizedEntity>[
            NormalizedEntity(
              type: EntityType.injury,
              value: 'کمر درد',
              confidence: 0.92,
              source: EntityMatch(
                ruleId: 'injury_back',
                type: EntityType.injury,
                rawText: 'کمر درد',
                rawValue: 'کمر درد',
                score: 0.92,
                start: 0,
                end: 8,
              ),
            ),
            NormalizedEntity(
              type: EntityType.equipment,
              value: 'دمبل',
              confidence: 0.88,
              source: EntityMatch(
                ruleId: 'equipment_dumbbell',
                type: EntityType.equipment,
                rawText: 'دمبل',
                rawValue: 'دمبل',
                score: 0.88,
                start: 10,
                end: 14,
              ),
            ),
          ],
        ),
      );

      expect(
        plan.sections.any((s) => s.type == CoachPromptSectionType.entities),
        isTrue,
      );
      final entitySection = plan.sections
          .firstWhere((s) => s.type == CoachPromptSectionType.entities);
      expect(entitySection.id, 'context.entities');
      expect(entitySection.priority, CoachPromptPriority.high);
      expect(entitySection.estimatedTokens, greaterThan(0));
    });

    test('omits entities section when normalizedEntities is empty', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          normalizedEntities: const <NormalizedEntity>[],
        ),
      );

      expect(
        plan.sections.any((s) => s.type == CoachPromptSectionType.entities),
        isFalse,
      );
    });

    test('limits entities to 10 items', () {
      final manyEntities = List<NormalizedEntity>.generate(
        15,
        (index) => NormalizedEntity(
          type: EntityType.equipment,
          value: 'equipment_$index',
          confidence: 0.9,
          source: EntityMatch(
            ruleId: 'equipment_$index',
            type: EntityType.equipment,
            rawText: 'equipment_$index',
            rawValue: 'equipment_$index',
            score: 0.9,
            start: 0,
            end: 12,
          ),
        ),
      );

      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          normalizedEntities: manyEntities,
        ),
      );

      final entitySection = plan.sections
          .firstWhere((s) => s.type == CoachPromptSectionType.entities);
      final content = entitySection.content as Map<String, Object?>;
      final entities = content['entities'] as List<Object?>;
      expect(entities.length, 10);
    });

    test('renders entities in prompt package output', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: richContext(),
          normalizedEntities: const <NormalizedEntity>[
            NormalizedEntity(
              type: EntityType.injury,
              value: 'کمر درد',
              confidence: 0.92,
              source: EntityMatch(
                ruleId: 'injury_back',
                type: EntityType.injury,
                rawText: 'کمر درد',
                rawValue: 'کمر درد',
                score: 0.92,
                start: 0,
                end: 8,
              ),
            ),
          ],
        ),
      );

      final rendered = PromptPackageRenderer.render(
        PromptPackage(
          id: 'test',
          intent: richContext().intent,
          sections: plan.sections
              .map((s) => s.toPromptSection())
              .toList(growable: false),
          budget: PromptBudget.standard,
          personality: PromptPersonality.gymAiCoach,
          version: PromptVersion.v1,
          metadata: PromptMetadata(
            intent: richContext().intent,
            createdAt: DateTime.now(),
            version: PromptVersion.v1,
            sectionCount: plan.sections.length,
            estimatedTokens: plan.estimatedTokens,
            estimatedCost: 1,
            requiresAI: true,
            knowledgeNodeId: null,
          ),
          contextKeys: plan.contextKeys,
          memoryKeys: plan.memoryKeys,
        ),
      );

      expect(rendered, contains('Extracted Entities'));
      expect(rendered, contains('کمر درد'));
      expect(rendered, contains('injury'));
    });
  });

  group('CoachPromptValidator', () {
    const planner = CoachPromptPlanner();
    const validator = CoachPromptValidator();

    test('includes decisions.lock and passes numeric lock validation', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: richContext()),
      );

      expect(plan.sections.any((s) => s.id == 'decisions.lock'), isTrue);
      expect(plan.sections.any((s) => s.id == 'user.card'), isTrue);
      final result = validator.validate(plan);
      expect(result.isValid, isTrue);
    });

    test('accepts valid plans with critical sections', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: richContext()),
      );

      final result = validator.validate(plan);

      expect(result.isValid, isTrue);
    });

    test('rejects plan without current question', () {
      final plan = planner.plan(
        CoachPromptPlanningRequest(
          coachContext: CoachContext(
            intent: AIIntent.generalChat,
            metadata: metadata,
          ),
        ),
      );

      final result = validator.validate(plan);

      expect(result.isValid, isFalse);
      expect(result.issues.join(' '), contains('Current question'));
    });
  });

  group('CoachPromptPlanner workout summary', () {
    const planner = CoachPromptPlanner();

    test('includes exercise details in recent workout summary', () {
      final context = CoachContext(
        intent: AIIntent.workoutGeneration,
        metadata: metadata,
        workoutHistory: <WorkoutDailyLog>[
          WorkoutDailyLog(
            userId: 'user_1',
            logDate: DateTime(2026, 7, 10),
            sessions: <WorkoutSessionLog>[
              WorkoutSessionLog(
                id: 'session_1',
                day: 'A',
                exercises: <WorkoutExerciseLog>[
                  NormalExerciseLog(
                    id: 'ex_1',
                    exerciseId: 1,
                    exerciseName: 'پرس سینه',
                    tag: 'chest',
                    style: 'sets_reps',
                    sets: <ExerciseSetLog>[
                      ExerciseSetLog(reps: 10, weight: 60.0, rpe: 7),
                      ExerciseSetLog(reps: 8, weight: 65.0, rpe: 8),
                    ],
                  ),
                  NormalExerciseLog(
                    id: 'ex_2',
                    exerciseId: 2,
                    exerciseName: 'پرس سر',
                    tag: 'shoulders',
                    style: 'sets_reps',
                    sets: <ExerciseSetLog>[
                      ExerciseSetLog(reps: 12, weight: 40.0, rpe: 6),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: context),
      );

      final workoutSection = plan.sections
          .firstWhere((s) => s.type == CoachPromptSectionType.workout);
      final content = workoutSection.content as Map<String, Object?>;
      final recentSessions = content['recentSessions'] as List<Object?>;
      expect(recentSessions.length, 1);
      final dayLog = recentSessions.first as Map<String, Object?>;
      expect(dayLog['date'], '2026-07-10');
      final sessions = dayLog['sessions'] as List<Object?>;
      expect(sessions.length, 1);
      final session = sessions.first as Map<String, Object?>;
      expect(session['day'], 'A');
      final exercises = session['exercises'] as List<Object?>;
      expect(exercises.length, 2);
      expect((exercises.first as Map<String, Object?>)['name'], 'پرس سینه');
      final firstSets = (exercises.first as Map<String, Object?>)['sets']
          as List<Object?>;
      expect(firstSets.length, 2);
      expect((firstSets.first as Map<String, Object?>)['reps'], 10);
      expect((firstSets.first as Map<String, Object?>)['weight_kg'], 60.0);
    });

    test('limits workout summary to 2 sessions and 6 exercises', () {
      final context = CoachContext(
        intent: AIIntent.workoutGeneration,
        metadata: metadata,
        workoutHistory: <WorkoutDailyLog>[
          WorkoutDailyLog(
            userId: 'user_1',
            logDate: DateTime(2026, 7, 10),
            sessions: <WorkoutSessionLog>[
              WorkoutSessionLog(
                id: 'session_1',
                day: 'A',
                exercises: List.generate(
                  8,
                  (i) => NormalExerciseLog(
                    id: 'ex_$i',
                    exerciseId: i,
                    exerciseName: 'حرکت $i',
                    tag: 'test',
                    style: 'sets_reps',
                    sets: <ExerciseSetLog>[
                      ExerciseSetLog(reps: 10, weight: 50.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
          WorkoutDailyLog(
            userId: 'user_1',
            logDate: DateTime(2026, 7, 9),
            sessions: <WorkoutSessionLog>[
              WorkoutSessionLog(
                id: 'session_2',
                day: 'B',
                exercises: List.generate(
                  8,
                  (i) => NormalExerciseLog(
                    id: 'ex_${i + 100}',
                    exerciseId: i + 100,
                    exerciseName: 'حرکت ${i + 100}',
                    tag: 'test',
                    style: 'sets_reps',
                    sets: <ExerciseSetLog>[
                      ExerciseSetLog(reps: 10, weight: 50.0),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      );

      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: context),
      );

      final workoutSection = plan.sections
          .firstWhere((s) => s.type == CoachPromptSectionType.workout);
      final content = workoutSection.content as Map<String, Object?>;
      final recentSessions = content['recentSessions'] as List<Object?>;
      expect(recentSessions.length, 2);
      for (final dayLog in recentSessions) {
        final sessions = (dayLog as Map<String, Object?>)['sessions']
            as List<Object?>;
        for (final session in sessions) {
          final exercises = (session as Map<String, Object?>)['exercises']
              as List<Object?>;
          expect(exercises.length, lessThanOrEqualTo(6));
        }
      }
    });

    test('includes superset exercises in workout summary', () {
      final context = CoachContext(
        intent: AIIntent.workoutGeneration,
        metadata: metadata,
        workoutHistory: <WorkoutDailyLog>[
          WorkoutDailyLog(
            userId: 'user_1',
            logDate: DateTime(2026, 7, 10),
            sessions: <WorkoutSessionLog>[
              WorkoutSessionLog(
                id: 'session_1',
                day: 'A',
                exercises: <WorkoutExerciseLog>[
                  SupersetExerciseLog(
                    id: 'ss_1',
                    tag: 'superset',
                    style: 'sets_reps',
                    exercises: <SupersetItemLog>[
                      SupersetItemLog(
                        exerciseId: 1,
                        exerciseName: 'پرس سینه',
                        sets: <ExerciseSetLog>[
                          ExerciseSetLog(reps: 10, weight: 60.0),
                        ],
                      ),
                      SupersetItemLog(
                        exerciseId: 2,
                        exerciseName: 'پرس سر',
                        sets: <ExerciseSetLog>[
                          ExerciseSetLog(reps: 12, weight: 40.0),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      );

      final plan = planner.plan(
        CoachPromptPlanningRequest(coachContext: context),
      );

      final workoutSection = plan.sections
          .firstWhere((s) => s.type == CoachPromptSectionType.workout);
      final content = workoutSection.content as Map<String, Object?>;
      final recentSessions = content['recentSessions'] as List<Object?>;
      expect(recentSessions.length, 1);
      final dayLog = recentSessions.first as Map<String, Object?>;
      final sessions = dayLog['sessions'] as List<Object?>;
      expect(sessions.length, 1);
      final session = sessions.first as Map<String, Object?>;
      final exercises = session['exercises'] as List<Object?>;
      expect(exercises.length, 1);
      final superset = exercises.first as Map<String, Object?>;
      expect(superset['name'], 'Superset');
      final items = superset['items'] as List<Object?>;
      expect(items.length, 2);
      expect((items.first as Map<String, Object?>)['name'], 'پرس سینه');
    });
  });

  group('CoachPipeline prompt planning stage', () {
    test('runs before prompt builder', () {
      expect(
        CoachPipelineConfig.defaultExecutionOrder,
        containsAllInOrder(<CoachPipelineStage>[
          CoachPipelineStage.promptPlanning,
          CoachPipelineStage.prompt,
        ]),
      );
    });
  });
}
