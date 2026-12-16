import 'package:gymaipro/ai/coach/coach_decision.dart';
import 'package:gymaipro/ai/config/coach_v2_config.dart';
import 'package:gymaipro/ai/context/coach_context.dart';
import 'package:gymaipro/ai/context/intent_detector.dart';
import 'package:gymaipro/ai/integration/coach_integration_result.dart';
import 'package:gymaipro/ai/integration/coach_state_integration.dart';
import 'package:gymaipro/ai/intent/intent_intelligence_engine.dart';
import 'package:gymaipro/ai/memory/memory_fact_confirmation_service.dart';
import 'package:gymaipro/ai/models/ai_chat_message.dart';
import 'package:gymaipro/ai/persistence/conversation_summary_service.dart';
import 'package:gymaipro/ai/services/coach_chat_daily_limit_service.dart';
import 'package:gymaipro/ai/skills/runtime/coach_skill_response.dart';
import 'package:gymaipro/ai/workout_modify/models/workout_modify_enums.dart';
import 'package:gymaipro/ai/workout_modify/models/workout_modify_result.dart';
import 'package:gymaipro/ai/workout_review/models/workout_review_result.dart';
import 'package:gymaipro/features/coach/application/coach_preview_seed_loader.dart';
import 'package:gymaipro/features/coach_chat/application/coach_chat_completion_service.dart';
import 'package:gymaipro/features/coach_chat/application/coach_chat_facade_result.dart';
import 'package:gymaipro/features/coach_chat/application/coach_chat_program_policy.dart';
import 'package:gymaipro/features/coach_chat/application/coach_chat_storage_service.dart';
import 'package:gymaipro/features/coach_chat/domain/coach_chat_models.dart';
import 'package:gymaipro/features/coach_chat/state/coach_chat_state.dart';
import 'package:gymaipro/features/product_experience/coach_experience_runtime_bridge.dart';
import 'package:gymaipro/features/product_experience/coach_feature_integration.dart';
import 'package:gymaipro/features/product_experience/coach_program_resolver.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/features/product_experience/product_experience_formatter.dart';
import 'package:gymaipro/utils/auth_helper.dart';

@Deprecated('Use CoachFeatureLoader')
typedef CoachChatPreviewLoader = CoachFeatureLoader;

class CoachChatFacade {
  CoachChatFacade({
    CoachFeatureLoader? coachLoader,
    @Deprecated('Use coachLoader') CoachFeatureLoader? previewLoader,
    CoachPreviewSeedProvider? seedLoader,
    IntentIntelligenceEngine? intentEngine,
    CoachProgramResolver? programResolver,
    CoachExperienceRuntimeBridge? runtimeBridge,
    CoachChatCompletionService? completionService,
    CoachChatStorageService? storageService,
    ConversationSummaryService? summaryService,
    MemoryFactConfirmationService? confirmationService,
    CoachChatDailyLimitService? chatDailyLimitService,
  }) : _coachLoader =
           coachLoader ??
           previewLoader ??
           CoachFeatureIntegration.defaultLoader(),
       _seedLoader = seedLoader,
       _intentEngine = intentEngine ?? IntentIntelligenceEngine(),
       _programResolver = programResolver ?? CoachProgramResolver(),
       _runtimeBridge = runtimeBridge ?? const CoachExperienceRuntimeBridge(),
       _completionService =
           completionService ?? CoachChatCompletionService(),
       _storageService = storageService ?? CoachChatStorageService(),
       _summaryService = summaryService ?? ConversationSummaryService(),
       _confirmationService =
           confirmationService ?? MemoryFactConfirmationService(),
       _chatDailyLimitService =
           chatDailyLimitService ?? CoachChatDailyLimitService();

  final CoachFeatureLoader _coachLoader;
  final CoachPreviewSeedProvider? _seedLoader;
  final IntentIntelligenceEngine _intentEngine;
  final CoachProgramResolver _programResolver;
  final CoachExperienceRuntimeBridge _runtimeBridge;
  final CoachChatCompletionService _completionService;
  final CoachChatStorageService _storageService;
  final ConversationSummaryService _summaryService;
  final MemoryFactConfirmationService _confirmationService;
  final CoachChatDailyLimitService _chatDailyLimitService;

  Future<CoachChatFacadeResult> load() async {
    final userId = _safeUserId();
    if (userId == null) {
      return const CoachChatFacadeResult(
        state: CoachChatState.empty(),
      );
    }

    final quota = await _loadQuota(userId);
    final messages = await _storageService.loadMessages(userId);
    if (messages.isEmpty) {
      return CoachChatFacadeResult(
        state: CoachChatState(
          status: CoachChatStatus.empty,
          quota: quota,
        ),
      );
    }

    return CoachChatFacadeResult(
      state: CoachChatState(
        status: CoachChatStatus.loaded,
        messages: messages,
        quota: quota,
      ),
    );
  }

  Future<CoachChatQuota?> loadQuota() async {
    final userId = _safeUserId();
    if (userId == null) return null;
    return _loadQuota(userId);
  }

  Future<void> persistMessages(List<CoachChatMessage> messages) async {
    final userId = _safeUserId();
    if (userId == null) return;
    await _storageService.saveMessages(userId, messages);
    try {
      await _summaryService.refreshIfNeeded(
        userId: userId,
        messages: messages,
        allowLlm: false,
      );
    } on Object {
      // Summary refresh must never block chat persistence.
    }
  }

  Future<CoachChatPreviewResponse> send(
    String prompt, {
    List<ChatMessage> history = const <ChatMessage>[],
    void Function(String partialText)? onPartialText,
  }) async {
    final userId = _safeUserId();
    if (userId != null) {
      final resolution = await _confirmationService.tryResolveFromUserMessage(
        userId: userId,
        message: prompt,
      );
      if (resolution != null) {
        return CoachChatPreviewResponse(
          message: CoachChatMessage(
            id: 'coach_confirm_${DateTime.now().microsecondsSinceEpoch}',
            role: CoachChatMessageRole.coach,
            type: CoachChatMessageType.memoryUpdate,
            text: resolution.reply,
            createdAt: DateTime.now(),
            cards: <CoachChatMessageCard>[
              CoachChatMessageCard(
                type: CoachChatCardType.memoryUpdate,
                title: ProductCopy.coachOpinion,
                items: <String>[
                  resolution.confirmed
                      ? 'ذخیره شد: ${resolution.pending.value}'
                      : 'ذخیره نشد: ${resolution.pending.value}',
                ],
              ),
            ],
          ),
        );
      }
    }

    final intent = _intentEngine
        .detect(IntentDetectionRequest(message: prompt))
        .primaryIntent;

    if (CoachChatProgramPolicy.shouldBlockChatProgramDelivery(
      intent: intent,
      userMessage: prompt,
    )) {
      return CoachChatPreviewResponse(
        message: CoachChatMessage(
          id: 'coach_program_redirect_${DateTime.now().microsecondsSinceEpoch}',
          role: CoachChatMessageRole.coach,
          type: CoachChatMessageType.normal,
          text: CoachChatProgramPolicy.redirectMessage,
          createdAt: DateTime.now(),
        ),
      );
    }

    if (userId != null) {
      final quota = await _chatDailyLimitService.load(userId: userId);
      if (!quota.canSend) {
        return CoachChatPreviewResponse(
          message: CoachChatMessage(
            id: 'coach_daily_limit_${DateTime.now().microsecondsSinceEpoch}',
            role: CoachChatMessageRole.coach,
            type: CoachChatMessageType.warning,
            text: ProductCopy.chatDailyLimitReached,
            createdAt: DateTime.now(),
          ),
        );
      }
    }

    // When Coach v2 runtime is enabled and no test seedLoader is injected,
    // CoachFeatureIntegration builds context inside processMessage; avoid
    // running all 13 providers twice per turn.
    String resolvedUserId = userId ?? '';
    CoachContext? seedContext;
    if (_seedLoader != null || !CoachV2Config.coachV2Enabled) {
      final seed = await (_seedLoader ?? CoachPreviewSeedLoader()).load(
        intent: intent,
        message: prompt,
      );
      resolvedUserId = seed.userId;
      seedContext = seed.context;
    }
    final result = await _coachLoader(
      userMessage: prompt,
      userId: resolvedUserId,
      context: seedContext,
      metadata: <String, Object?>{
        'feature': 'coach_chat',
        'surface': 'coach_chat',
        CoachStateMetadataKeys.sessionId: 'coach_chat_$resolvedUserId',
      },
    );
    final text = await _completionService.resolveResponse(
      result: result,
      userMessage: prompt,
      history: history,
      intent: intent,
      onPartial: onPartialText,
    );

    if (userId != null &&
        result.decision.status == CoachDecisionStatus.allowed) {
      try {
        await _chatDailyLimitService.recordSuccessfulReply(userId: userId);
      } on Object {
        // Quota bookkeeping must never block a successful coach reply.
      }
    }

    return map(
      result,
      prompt: prompt,
      intent: intent,
      resolvedText: text,
    );
  }

  Future<CoachChatPreviewResponse> map(
    CoachIntegrationResult result, {
    required String prompt,
    AIIntent? intent,
    String? resolvedText,
  }) async {
    final resolvedIntent = intent ?? result.intent;
    final response = result.skillExecutionResult?.response;
    var text = resolvedText ??
        response?.message ??
        result.responsePlan.localMessage ??
        result.decision.localResponse ??
        result.decision.followUpQuestion ??
        'الان پاسخی آماده نشد. لطفاً دوباره بپرس.';

    final pending = result.memoryApplication?.pendingConfirmations ??
        const <PendingMemoryConfirmation>[];
    if (pending.isNotEmpty) {
      final confirmPrompt = pending.last.prompt;
      if (!text.contains(confirmPrompt)) {
        text = '${text.trim()}\n\n$confirmPrompt';
      }
    }

    final resolved = await _programResolver.resolve(result: result);
    final review = resolvedIntent == AIIntent.progressAnalysis
        ? _runtimeBridge.reviewProgram(
            program: resolved?.aiProgram,
            context: result.coachContext,
          )
        : null;
    final modification = resolvedIntent == AIIntent.workoutModification
        ? _runtimeBridge.modifyProgram(
            program: resolved?.aiProgram,
            context: result.coachContext,
            modifications: prompt.contains('جایگزین')
                ? const <WorkoutModificationType>[
                    WorkoutModificationType.replaceExercise,
                  ]
                : const <WorkoutModificationType>[
                    WorkoutModificationType.recoveryAdaptation,
                  ],
          )
        : null;

    final cards = (resolvedText != null && !result.isLocalResponse)
        ? _buildAiReplyCards(pending: pending)
        : _buildCards(
            result: result,
            response: response,
            resolvedIntent: resolvedIntent,
            prompt: prompt,
            review: review,
            modification: modification,
            pending: pending,
          );

    return CoachChatPreviewResponse(
      message: CoachChatMessage(
        id: 'coach_${DateTime.now().microsecondsSinceEpoch}',
        role: CoachChatMessageRole.coach,
        type: pending.isNotEmpty
            ? CoachChatMessageType.followUpQuestion
            : _messageType(result),
        text: text.trim().isEmpty
            ? 'الان پاسخی آماده نشد. لطفاً دوباره بپرس.'
            : (resolvedText != null
                ? text
                : ProductExperienceFormatter.humanizeReason(text)),
        createdAt: DateTime.now(),
        cards: cards,
      ),
      thinkingSteps: ProductExperienceFormatter.thinkingSteps(result),
    );
  }

  CoachChatMessageType _messageType(CoachIntegrationResult result) {
    if (result.decision.requiresFollowUp ||
        result.decision.missingData.isNotEmpty ||
        (result.conversationState?.pendingQuestions.isNotEmpty ?? false)) {
      return CoachChatMessageType.followUpQuestion;
    }
    if (result.isLocalResponse) {
      return CoachChatMessageType.localSkillResponse;
    }
    if (result.responsePlan.requiresAI) {
      return CoachChatMessageType.aiResponse;
    }
    return CoachChatMessageType.normal;
  }

  /// AI prose already contains the answer — keep only actionable/safety cards.
  List<CoachChatMessageCard> _buildAiReplyCards({
    required List<PendingMemoryConfirmation> pending,
  }) {
    if (pending.isEmpty) return const <CoachChatMessageCard>[];
    return <CoachChatMessageCard>[
      CoachChatMessageCard(
        type: CoachChatCardType.memoryUpdate,
        title: 'تأیید اطلاعات',
        items: pending.map((item) => item.prompt).toList(growable: false),
      ),
    ];
  }

  List<CoachChatMessageCard> _buildCards({
    required CoachIntegrationResult result,
    required CoachSkillResponse? response,
    required AIIntent resolvedIntent,
    required String prompt,
    required WorkoutReviewResult? review,
    required WorkoutModificationResult? modification,
    required List<PendingMemoryConfirmation> pending,
  }) {
    final coachNotes = ProductExperienceFormatter.coachNotes(result);
    final trainingInsights = ProductExperienceFormatter.insights(
      result.coachContext,
      result,
    );

    // Consult chat: avoid dumping every pipeline artifact as accordion cards.
    final keepExplainCards = resolvedIntent == AIIntent.workoutToday ||
        resolvedIntent == AIIntent.workoutModification ||
        resolvedIntent == AIIntent.progressAnalysis;

    return <CoachChatMessageCard>[
      ...<CoachChatMessageCard?>[
        if (keepExplainCards && response?.explanation != null)
          _card(
            type: CoachChatCardType.explanation,
            title: ProductExperienceFormatter.localizeCardTitle(
              response!.explanation!.summary,
            ),
            items: response.explanation!.bullets,
          ),
        if ((response?.warnings ?? const []).isNotEmpty)
          _card(
            type: CoachChatCardType.warning,
            title: ProductExperienceFormatter.localizeCardTitle('Warnings'),
            items: response!.warnings,
          ),
        if (keepExplainCards && (response?.nextActions ?? const []).isNotEmpty)
          _card(
            type: CoachChatCardType.nextAction,
            title: ProductExperienceFormatter.localizeCardTitle('Next Actions'),
            items: response!.nextActions,
          ),
        if (keepExplainCards && coachNotes.isNotEmpty)
          _card(
            type: CoachChatCardType.coachNotes,
            title: ProductExperienceFormatter.localizeCardTitle('Coach Notes'),
            items: coachNotes,
          ),
        if (keepExplainCards && trainingInsights.isNotEmpty)
          _card(
            type: CoachChatCardType.knowledgeInsight,
            title: ProductExperienceFormatter.localizeCardTitle(
              'Knowledge Insight',
            ),
            items: trainingInsights.take(2).toList(growable: false),
          ),
        if (pending.isNotEmpty)
          _card(
            type: CoachChatCardType.memoryUpdate,
            title: 'تأیید اطلاعات',
            items: pending.map((item) => item.prompt).toList(),
          ),
      ].whereType<CoachChatMessageCard>(),
      if (review != null && review.enabled)
        CoachChatMessageCard(
          type: CoachChatCardType.reviewResult,
          title: ProductCopy.whyThisSuggestion,
          items: ProductExperienceFormatter.reviewSummaryLines(review),
        ),
      if (modification != null && modification.enabled)
        CoachChatMessageCard(
          type: CoachChatCardType.modificationPreview,
          title: ProductCopy.coachOpinion,
          items: _runtimeBridge.formatModification(modification),
        ),
    ].where((card) => card.items.isNotEmpty).toList(growable: false);
  }

  CoachChatMessageCard? _card({
    required CoachChatCardType type,
    required String title,
    required List<String> items,
  }) {
    final visible = _displayItems(items);
    if (visible.isEmpty) return null;
    return CoachChatMessageCard(type: type, title: title, items: visible);
  }

  List<String> _displayItems(List<String> items) {
    return items
        .map(ProductExperienceFormatter.humanizeReason)
        .where((item) => item.trim().isNotEmpty)
        .take(4)
        .toList(growable: false);
  }

  Future<CoachChatQuota> _loadQuota(String userId) async {
    final snapshot = await _chatDailyLimitService.load(userId: userId);
    return CoachChatQuota(
      used: snapshot.used,
      limit: snapshot.limit,
      unlimited: snapshot.unlimited,
    );
  }

  String? _safeUserId() {
    try {
      final userId = AuthHelper.currentUserIdSync;
      if (userId == null || userId.isEmpty) return null;
      return userId;
    } on Object {
      return null;
    }
  }
}
