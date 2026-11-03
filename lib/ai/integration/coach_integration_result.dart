import 'package:gymaipro/ai/coach/coach_decision.dart';
import 'package:gymaipro/ai/coach/coach_reason.dart';
import 'package:gymaipro/ai/context/coach_context.dart';
import 'package:gymaipro/ai/context/context_models.dart';
import 'package:gymaipro/ai/context/intent_detector.dart';
import 'package:gymaipro/ai/integration/entity_memory_integration.dart';
import 'package:gymaipro/ai/integration/integration_event.dart';
import 'package:gymaipro/ai/planner/coach_action.dart';
import 'package:gymaipro/ai/planner/coach_executor.dart';
import 'package:gymaipro/ai/planner/coach_response_plan.dart';
import 'package:gymaipro/ai/planner/response_priority.dart';
import 'package:gymaipro/ai/planner/response_step.dart';
import 'package:gymaipro/ai/prompt/prompt_package.dart';
import 'package:gymaipro/ai/pipeline/coach_pipeline_mode.dart';
import 'package:gymaipro/ai/pipeline/coach_pipeline_trace.dart';
import 'package:gymaipro/ai/skills/runtime/coach_skill_execution_result.dart';
import 'package:gymaipro/ai/state/coach_conversation_state.dart';

/// Result returned by the Coach v2 integration pipeline.
class CoachIntegrationResult {
  const CoachIntegrationResult({
    required this.intent,
    required this.coachContext,
    required this.decision,
    required this.responsePlan,
    required this.executorPreview,
    required this.processingTime,
    required this.missingProviders,
    required this.missingData,
    required this.confidence,
    required this.estimatedCost,
    required this.estimatedTokens,
    required this.estimatedLatency,
    required this.logs,
    this.promptPackage,
    this.conversationState,
    this.memoryApplication,
    this.pipelineTrace,
    this.skillExecutionResult,
    this.isLocalResponse = false,
    this.pipelineMode,
    this.executionInstruction,
  });

  /// Hub / teaser load: seed context only — no Coach pipeline / LLM cost.
  factory CoachIntegrationResult.hubSeed({
    required CoachContext coachContext,
    required Duration processingTime,
  }) {
    const decision = CoachDecision(
      shouldCallAI: false,
      missingData: <String>[],
      requiredProviders: <AIContextProviderKey>{},
      missingProviders: <AIContextProviderKey>{},
      decisionReason: <CoachReason>{CoachReason.localAnswer},
      confidence: 1,
      notes: <String>[
        'Coach hub seed-only load; pipeline skipped.',
      ],
    );
    const responsePlan = CoachResponsePlan(
      id: 'hub_seed',
      intent: AIIntent.workoutToday,
      action: CoachAction.localResponse,
      requiresAI: false,
      requiredProviders: <AIContextProviderKey>{},
      missingProviders: <AIContextProviderKey>{},
      followUpQuestions: <String>[],
      contextKeys: <AIContextProviderKey>{},
      confidence: 1,
      estimatedTokens: 0,
      estimatedCost: 0,
      estimatedLatency: Duration.zero,
      notes: <String>['Hub teaser from local seed context.'],
      steps: <ResponseStep>[
        ResponseStep(
          id: 'hub_seed',
          action: CoachAction.localResponse,
          priority: ResponsePriority.high,
          description: 'Prepared hub seed-only preview.',
        ),
      ],
    );
    return CoachIntegrationResult(
      intent: AIIntent.workoutToday,
      coachContext: coachContext,
      decision: decision,
      responsePlan: responsePlan,
      executorPreview: const CoachExecutionPreview(
        plan: responsePlan,
        target: CoachExecutionTarget.local,
        wouldExecute: false,
        description: 'Hub seed-only preview; no pipeline execution.',
      ),
      processingTime: processingTime,
      missingProviders: const <AIContextProviderKey>{},
      missingData: const <String>[],
      confidence: 1,
      estimatedCost: 0,
      estimatedTokens: 0,
      estimatedLatency: Duration.zero,
      logs: const <IntegrationEvent>[],
      isLocalResponse: true,
      executionInstruction: ExecutionInstruction.previewOnly,
    );
  }

  /// Builds a result from a successful local skill runtime execution.
  factory CoachIntegrationResult.local({
    required AIIntent intent,
    required CoachContext coachContext,
    required CoachSkillExecutionResult skillExecution,
    required Duration processingTime,
    required List<IntegrationEvent> logs,
    CoachConversationState? conversationState,
    EntityMemoryApplicationResult? memoryApplication,
    CoachPipelineTrace? pipelineTrace,
    CoachPipelineMode? pipelineMode,
  }) {
    final message = skillExecution.response.message ?? '';
    final decision = CoachDecision(
      shouldCallAI: false,
      localResponse: message,
      missingData: const <String>[],
      requiredProviders: const <AIContextProviderKey>{},
      missingProviders: const <AIContextProviderKey>{},
      decisionReason: const <CoachReason>{CoachReason.localAnswer},
      confidence: skillExecution.response.confidence,
      notes: <String>[
        'Local skill runtime response from ${skillExecution.skillId}.',
      ],
    );
    final responsePlan = CoachResponsePlan(
      id: 'skill_${skillExecution.skillId}',
      intent: intent,
      action: CoachAction.localResponse,
      requiresAI: false,
      requiredProviders: const <AIContextProviderKey>{},
      missingProviders: const <AIContextProviderKey>{},
      followUpQuestions: const <String>[],
      localMessage: message,
      contextKeys: const <AIContextProviderKey>{},
      confidence: skillExecution.response.confidence,
      estimatedTokens: 0,
      estimatedCost: 0,
      estimatedLatency: skillExecution.executionTime,
      notes: const <String>['Generated by local skill runtime.'],
      steps: const <ResponseStep>[
        ResponseStep(
          id: 'skill_local_response',
          action: CoachAction.localResponse,
          priority: ResponsePriority.high,
          description: 'Prepared LOCAL_RESPONSE route.',
        ),
      ],
    );
    final executorPreview = CoachExecutionPreview(
      plan: responsePlan,
      target: CoachExecutionTarget.local,
      wouldExecute: false,
      description:
          'Local skill ${skillExecution.skillId} response ready.',
    );

    return CoachIntegrationResult(
      intent: intent,
      coachContext: coachContext,
      decision: decision,
      responsePlan: responsePlan,
      executorPreview: executorPreview,
      processingTime: processingTime,
      missingProviders: const <AIContextProviderKey>{},
      missingData: const <String>[],
      confidence: skillExecution.response.confidence,
      estimatedCost: 0,
      estimatedTokens: 0,
      estimatedLatency: skillExecution.executionTime,
      logs: logs,
      conversationState: conversationState,
      memoryApplication: memoryApplication,
      pipelineTrace: pipelineTrace,
      skillExecutionResult: skillExecution,
      isLocalResponse: true,
      pipelineMode: pipelineMode,
      executionInstruction: ExecutionInstruction.localResponse,
    );
  }

  /// Detected intent.
  final AIIntent intent;

  /// Unified coach context package.
  final CoachContext coachContext;

  /// Coach decision produced before planning.
  final CoachDecision decision;

  /// Response plan generated from the decision.
  final CoachResponsePlan responsePlan;

  /// Structured prompt package for Coach v2 rendering.
  final PromptPackage? promptPackage;

  /// Conversation state snapshot after state-engine integration.
  final CoachConversationState? conversationState;

  /// Memory write result for this turn (auto + pending confirmations).
  final EntityMemoryApplicationResult? memoryApplication;

  /// Dry-run execution preview.
  final CoachExecutionPreview executorPreview;

  /// Total processing time for the pipeline.
  final Duration processingTime;

  /// Required providers that were missing.
  final Set<AIContextProviderKey> missingProviders;

  /// Required data fields that were missing.
  final List<String> missingData;

  /// Decision/plan confidence.
  final double confidence;

  /// Estimated relative cost.
  final double estimatedCost;

  /// Estimated token budget.
  final int estimatedTokens;

  /// Estimated latency.
  final Duration estimatedLatency;

  /// In-memory pipeline logs.
  final List<IntegrationEvent> logs;

  /// Unified pipeline trace when the orchestrator path is used.
  final CoachPipelineTrace? pipelineTrace;

  /// Local skill runtime execution result when a skill answered locally.
  final CoachSkillExecutionResult? skillExecutionResult;

  /// Whether the integration result came from local skill runtime.
  final bool isLocalResponse;

  /// Pipeline execution mode when the orchestrator path was used.
  final CoachPipelineMode? pipelineMode;

  /// Execution instruction produced by the Coach v2 pipeline.
  final ExecutionInstruction? executionInstruction;
}
