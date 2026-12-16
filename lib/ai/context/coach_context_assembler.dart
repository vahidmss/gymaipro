import 'package:gymaipro/ai/context/adapters/memory_context_adapter.dart';
import 'package:gymaipro/ai/context/coach_context.dart';
import 'package:gymaipro/ai/context/coach_context_metadata.dart';
import 'package:gymaipro/ai/context/coach_context_patch.dart';
import 'package:gymaipro/ai/context/coach_conversation_summary.dart';
import 'package:gymaipro/ai/context/coach_profile_metrics.dart';
import 'package:gymaipro/ai/context/context_builder.dart';
import 'package:gymaipro/ai/context/context_models.dart';
import 'package:gymaipro/ai/context/intent_detector.dart';
import 'package:gymaipro/ai/context/providers/base_context_provider.dart';
import 'package:gymaipro/ai/memory/coach_memory.dart';
import 'package:gymaipro/ai/memory/memory_context_projector.dart';
import 'package:gymaipro/ai/persistence/conversation_summary_repository.dart';
import 'package:gymaipro/services/weekly_muscle_heatmap_service.dart';
import 'package:gymaipro/workout_log/models/workout_program_log.dart';

/// Assembles immutable [CoachContext] packages from provider output.
class CoachContextAssembler {
  CoachContextAssembler({
    AIContextBuilder? contextBuilder,
    MemoryContextAdapter? memoryAdapter,
    MemoryContextProjector memoryProjector = const MemoryContextProjector(),
    ConversationSummaryRepository? summaryRepository,
  }) : _contextBuilder = contextBuilder ?? AIContextBuilder.standard(),
       _memoryAdapter = memoryAdapter ?? MemoryContextAdapter(),
       _memoryProjector = memoryProjector,
       _summaryRepository =
           summaryRepository ?? ConversationSummaryRepository();

  final AIContextBuilder _contextBuilder;
  final MemoryContextAdapter _memoryAdapter;
  final MemoryContextProjector _memoryProjector;
  final ConversationSummaryRepository _summaryRepository;

  /// Builds a unified coach context for [intent] and [selection].
  Future<CoachContext> assemble({
    required AIContextRequest request,
    required AIIntent intent,
    required AIContextProviderSelection selection,
    DateTime? buildTime,
  }) async {
    final resolvedBuildTime = buildTime ?? DateTime.now();
    final patch = await _contextBuilder.buildForProviders(
      request,
      selection.providers,
    );
    final memories =
        request.memorySnapshot ??
        await _memoryAdapter.loadActiveMemories(request.userId);
    final conversationSummary = await _summaryRepository.loadSummary(
      request.userId,
    );

    return _mapToCoachContext(
      intent: intent,
      request: request,
      patch: patch,
      memories: memories,
      conversationSummary: conversationSummary,
      selection: selection,
      buildTime: resolvedBuildTime,
    );
  }

  CoachContext _mapToCoachContext({
    required AIIntent intent,
    required AIContextRequest request,
    required CoachContextPatch patch,
    required List<CoachMemory> memories,
    required CoachConversationSummary conversationSummary,
    required AIContextProviderSelection selection,
    required DateTime buildTime,
  }) {
    final profile = Map<String, Object?>.from(
      patch.profile ?? const <String, Object?>{},
    );
    final goals = List<String>.from(patch.goals ?? const <String>[]);
    final restrictions = List<String>.from(
      patch.restrictions ?? const <String>[],
    );
    final equipment = List<String>.from(patch.equipment ?? const <String>[]);
    final preferences = Map<String, Object?>.from(
      patch.preferences ?? const <String, Object?>{},
    );
    final memoryProjection = _memoryProjector.project(memories);
    // Explicit DB profile values always take precedence over chat-inferred memory.
    for (final entry in memoryProjection.profile.entries) {
      final existing = profile[entry.key];
      final existingEmpty =
          existing == null ||
          (existing is String && existing.trim().isEmpty) ||
          (existing is Iterable && existing.isEmpty);
      if (existingEmpty && entry.value != null) {
        profile[entry.key] = entry.value;
      }
    }
    goals.addAll(memoryProjection.goals);
    restrictions.addAll(memoryProjection.restrictions);
    equipment.addAll(memoryProjection.equipment);
    for (final entry in memoryProjection.preferences.entries) {
      preferences.putIfAbsent(entry.key, () => entry.value);
    }
    // Questionnaire / lifestyle aliases often live under preferences.
    for (final key in <String>[
      ...CoachProfileMetrics.heightKeys,
      ...CoachProfileMetrics.weightKeys,
      ...CoachProfileMetrics.bodyFatKeys,
    ]) {
      if (!_hasPositiveNumber(profile[key]) &&
          _hasPositiveNumber(preferences[key])) {
        profile[key] = preferences[key];
      }
    }
    CoachProfileMetrics.enrich(profile);
    final activeProgram = patch.activeProgram == null
        ? null
        : Map<String, Object?>.from(patch.activeProgram!);
    final workoutHistory = List<WorkoutDailyLog>.from(
      patch.workoutHistory ?? const <WorkoutDailyLog>[],
    );
    final nutrition = Map<String, Object?>.from(
      patch.nutrition ?? const <String, Object?>{},
    );
    final apiUsage = Map<String, Object?>.from(
      patch.apiUsage ?? const <String, Object?>{},
    );
    final currentQuestion = patch.currentQuestion ?? request.currentQuestion;

    final sourceCount = _sourceCount(
      profile: profile,
      goals: goals,
      restrictions: restrictions,
      equipment: equipment,
      preferences: preferences,
      activeProgram: activeProgram,
      workoutHistory: workoutHistory,
      weeklyHeatmap: patch.weeklyHeatmap,
      nutrition: nutrition,
      memories: memories,
      apiUsage: apiUsage,
      currentQuestion: currentQuestion,
    );

    final missingProviders = <AIContextProviderKey>{
      ...selection.missingRequiredProviders,
      ...selection.missingOptionalProviders,
    };

    return CoachContext(
      intent: intent,
      profile: profile,
      goals: goals,
      restrictions: restrictions,
      equipment: equipment,
      preferences: preferences,
      activeProgram: activeProgram,
      workoutHistory: workoutHistory,
      weeklyHeatmap: patch.weeklyHeatmap,
      nutrition: nutrition,
      memories: memories,
      apiUsage: apiUsage,
      currentQuestion: currentQuestion,
      conversationSummary: conversationSummary,
      metadata: CoachContextMetadata(
        buildTime: buildTime,
        sourceCount: sourceCount,
        missingProviders: Set<AIContextProviderKey>.unmodifiable(
          missingProviders,
        ),
        confidence: _confidence(
          sourceCount: sourceCount,
          missingRequired: selection.missingRequiredProviders.length,
        ),
        contextVersion: CoachContext.contextVersion,
      ),
    );
  }

  int _sourceCount({
    required Map<String, Object?> profile,
    required List<String> goals,
    required List<String> restrictions,
    required List<String> equipment,
    required Map<String, Object?> preferences,
    required Map<String, Object?>? activeProgram,
    required List<WorkoutDailyLog> workoutHistory,
    required WeeklyMuscleHeatmapResult? weeklyHeatmap,
    required Map<String, Object?> nutrition,
    required List<CoachMemory> memories,
    required Map<String, Object?> apiUsage,
    required String? currentQuestion,
  }) {
    var count = 0;
    if (profile.isNotEmpty) count++;
    if (goals.isNotEmpty) count++;
    if (restrictions.isNotEmpty) count++;
    if (equipment.isNotEmpty) count++;
    if (preferences.isNotEmpty) count++;
    if (activeProgram != null && activeProgram.isNotEmpty) count++;
    if (workoutHistory.isNotEmpty) count++;
    if (weeklyHeatmap != null && weeklyHeatmap.hasHeatmapData) count++;
    if (nutrition.isNotEmpty) count++;
    if (memories.isNotEmpty) count++;
    if (apiUsage.isNotEmpty) count++;
    if (currentQuestion != null && currentQuestion.trim().isNotEmpty) count++;
    return count;
  }

  bool _hasPositiveNumber(Object? value) {
    if (value is num) return value > 0;
    final parsed = double.tryParse(value?.toString().trim() ?? '');
    return parsed != null && parsed > 0;
  }

  double _confidence({required int sourceCount, required int missingRequired}) {
    if (sourceCount == 0) return 0;
    final base = 0.45 + (sourceCount * 0.05);
    final penalty = missingRequired * 0.08;
    return (base - penalty).clamp(0, 1);
  }
}
