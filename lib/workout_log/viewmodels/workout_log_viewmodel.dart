import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/achievements/achievement_hooks.dart';
import 'package:gymaipro/models/exercise.dart';
import 'package:gymaipro/features/product_experience/active_program_catalog_service.dart';
import 'package:gymaipro/features/product_experience/active_workout_session_service.dart';
import 'package:gymaipro/features/product_experience/domain/coach_observation.dart';
import 'package:gymaipro/features/product_experience/domain/session_debrief.dart';
import 'package:gymaipro/features/product_experience/domain/workout_exercise_coach_feedback.dart';
import 'package:gymaipro/features/session_analysis/application/session_analysis_assembler.dart';
import 'package:gymaipro/features/session_analysis/application/session_analysis_completion_signals.dart';
import 'package:gymaipro/features/session_analysis/application/session_analysis_store.dart';
import 'package:gymaipro/features/session_analysis/application/workout_log_session_bridge.dart';
import 'package:gymaipro/features/session_analysis/domain/session_analysis_eligibility.dart';
import 'package:gymaipro/features/session_analysis/domain/session_analysis_snapshot.dart';
import 'package:gymaipro/my_club/models/athlete_hub_models.dart';
import 'package:gymaipro/my_club/services/athlete_hub_service.dart';
import 'package:gymaipro/ranking/services/ranking_tracker_helper.dart';
import 'package:gymaipro/services/active_program_service.dart';
import 'package:gymaipro/services/muscle_heatmap_aggregate.dart';
import 'package:gymaipro/services/custom_exercise_service.dart';
import 'package:gymaipro/services/exercise_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/workout_log/models/previous_exercise_performance.dart';
import 'package:gymaipro/workout_log/models/workout_program_log.dart';
import 'package:gymaipro/workout_log/services/beginner_starter_program_service.dart';
import 'package:gymaipro/workout_log/services/workout_program_log_service.dart';
import 'package:gymaipro/workout_log/utils/program_log_date_bounds.dart';
import 'package:gymaipro/workout_log/utils/workout_day_identity.dart';
import 'package:gymaipro/workout_log/widgets/workout_pro_modals.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';
import 'package:gymaipro/workout_plan_builder/services/workout_program_service.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:uuid/uuid.dart';

class WorkoutLogViewModel extends ChangeNotifier {
  final WorkoutProgramService _workoutProgramService = WorkoutProgramService();
  final ActiveProgramService _activeProgramService = ActiveProgramService();
  final ExerciseService _exerciseService = ExerciseService();
  final WorkoutDailyLogService _workoutLogService = WorkoutDailyLogService();

  Jalali _selectedDate = Jalali.now();
  WorkoutProgram? _selectedProgram;
  WorkoutSession? _selectedSession;

  final Map<String, List<Map<String, TextEditingController>>>
  _exerciseControllers = {};
  final Map<String, List<bool>> _setSavedStatus = {};
  final Map<String, List<Map<String, FocusNode>>> _exerciseFocusNodes = {};
  final Map<int, Exercise> _exerciseDetails = {};
  final Map<String, bool> _collapsedExercises = {};
  final Map<String, WorkoutExerciseCoachFeedback> _exerciseCoachFeedback = {};
  /// exercise catalog id → ست‌های آخرین جلسهٔ قبلی
  final Map<int, List<PreviousExerciseSet>> _previousSetsByExerciseId = {};
  final Map<int, DateTime> _previousLogDateByExerciseId = {};
  SessionAnalysisSnapshot? _dayAnalysis;

  bool _hasTodayLog = false;
  bool _isLoadingTodayLog = true;
  bool _isLoadingDayLog = false;
  bool _awaitingSessionPickAfterDateChange = false;
  String? _loggedSessionDay;
  int? _loggedSessionDateKey;
  final Map<String, Timer> _autoSaveTimers = {};
  final Map<String, Timer> _heatmapPreviewTimers = {};
  int _dbSaveGeneration = 0;
  int _dayLoadGeneration = 0;
  int _sessionLoadGeneration = 0;
  Future<void> _saveQueue = Future<void>.value();
  final Set<String> _markedProgramUsedIds = <String>{};
  Map<int, ExercisePrRecord> _historicalPrs = <int, ExercisePrRecord>{};
  final Map<String, List<String>> _setTypes = <String, List<String>>{};
  final Map<String, String> _exerciseNotes = <String, String>{};
  int? _sessionDurationSeconds;
  bool _isLoadingData = false;
  /// وقتی پد عددی باز است، تایپ نباید auto-save کند.
  bool _suppressAutoSave = false;
  bool _isDisposed = false;
  MuscleHeatmapSnapshot? _sessionHeatmapCache;
  bool _sessionHeatmapDirty = true;

  /// فقط برای به‌روزرسانی چیپ/شیت نقشه — بدون rebuild کل صفحه.
  final ValueNotifier<int> sessionHeatmapTick = ValueNotifier(0);

  /// پیشرفت جلسه (ست‌های ثبت‌شده) — نوار بالا بدون rebuild کل صفحه.
  final ValueNotifier<int> sessionProgressTick = ValueNotifier(0);

  /// revision هر حرکت — فقط همان کارت rebuild شود.
  final Map<String, ValueNotifier<int>> _exerciseRevision = {};

  // Getters
  Jalali get selectedDate => _selectedDate;
  WorkoutProgram? get selectedProgram => _selectedProgram;
  WorkoutSession? get selectedSession => _selectedSession;

  /// بازه مجاز تاریخ ثبت برای برنامهٔ فعال (از شروع مالکیت تا min(انقضا، امروز)).
  /// در حالت تمرین آزاد، امکان ثبت تا یک سال قبل تا امروز فراهم است.
  ProgramLogDateBounds? get logDateBounds {
    if (isFreeWorkoutMode) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      return ProgramLogDateBounds(
        from: today.subtract(const Duration(days: 365)),
        to: today,
      );
    }
    return ProgramLogDateBounds.forProgram(_selectedProgram);
  }

  /// Resolves the active auth user id (used to key local workout timers/drafts).
  Future<String?> resolveActiveUserId() async {
    return GymBackend.instance.client.auth.currentUser?.id;
  }

  /// Records total active duration seconds on the current session log and saves.
  Future<void> recordSessionDuration(int seconds) async {
    final clamped = seconds.clamp(0, 86400);
    if (clamped <= 0) return;
    _sessionDurationSeconds = clamped;
    if (_selectedSession != null && hasAnySavedSet) {
      await _persistSessionToDatabase(
        sessionDay: _selectedSession!.day,
        generation: _dbSaveGeneration,
      );
    }
  }

  bool isLogDateAllowed(Jalali date) {
    final bounds = logDateBounds;
    if (bounds == null) return true;
    return bounds.containsJalali(date);
  }
  Map<String, List<Map<String, TextEditingController>>>
  get exerciseControllers => _exerciseControllers;
  Map<String, List<bool>> get setSavedStatus => _setSavedStatus;
  Map<String, List<Map<String, FocusNode>>> get exerciseFocusNodes =>
      _exerciseFocusNodes;
  Map<int, Exercise> get exerciseDetails => _exerciseDetails;
  Map<String, bool> get collapsedExercises => _collapsedExercises;
  Map<String, WorkoutExerciseCoachFeedback> get exerciseCoachFeedback =>
      _exerciseCoachFeedback;
  Map<int, List<PreviousExerciseSet>> get previousSetsByExerciseId =>
      _previousSetsByExerciseId;
  Map<int, DateTime> get previousLogDateByExerciseId =>
      _previousLogDateByExerciseId;
  SessionAnalysisSnapshot? get dayAnalysis => _dayAnalysis;
  bool get isAnalysisMode => _dayAnalysis != null;
  Map<String, dynamic>? get _dayAnalysisJson {
    final snapshot = _dayAnalysis;
    if (snapshot == null) return null;
    return Map<String, dynamic>.from(snapshot.toJson());
  }
  bool get hasTodayLog => _hasTodayLog;
  bool get isLoadingTodayLog => _isLoadingTodayLog;
  bool get isLoadingDayLog => _isLoadingDayLog;
  String? get loggedSessionDay => _loggedSessionDay;

  /// (completed, total) ست‌های جلسهٔ فعلی.
  (int, int) get sessionSetCounts {
    var completed = 0;
    var total = 0;
    for (final status in _setSavedStatus.values) {
      total += status.length;
      for (final saved in status) {
        if (saved) completed++;
      }
    }
    return (completed, total);
  }

  bool get hasAnySavedSet {
    for (final status in _setSavedStatus.values) {
      if (status.any((s) => s)) return true;
    }
    return false;
  }

  SessionAnalysisProgramKind _analysisProgramKind =
      SessionAnalysisProgramKind.unsupported;
  bool _isFinishingAnalysis = false;

  SessionAnalysisProgramKind get analysisProgramKind => _analysisProgramKind;
  bool get isFinishingAnalysis => _isFinishingAnalysis;

  bool get canFinishAndAnalyze =>
      SessionAnalysisEligibility.canShowFinishCta(_analysisProgramKind) &&
      hasAnySavedSet &&
      _selectedSession != null;

  /// Show finish chrome (enabled or disabled) once an eligible session is open.
  bool get showFinishAndAnalyzeChrome =>
      SessionAnalysisEligibility.canShowFinishCta(_analysisProgramKind) &&
      _selectedSession != null;

  Future<void> refreshAnalysisEligibility() async {
    try {
      final option =
          await ActiveProgramCatalogService().getActiveProgramOption();
      if (option != null) {
        _analysisProgramKind =
            SessionAnalysisEligibility.fromActiveOption(option);
        _safeNotifyListeners();
        return;
      }
    } on Object {
      // Fall through to program flags.
    }

    final program = _selectedProgram;
    if (program == null) {
      _analysisProgramKind = SessionAnalysisProgramKind.unsupported;
    } else if (program.isSelfServiceAi) {
      _analysisProgramKind = SessionAnalysisProgramKind.aiSupervised;
    } else if (_looksLikeStarterProgram(program)) {
      _analysisProgramKind = SessionAnalysisProgramKind.starter;
    } else {
      // Starter programs are not isSelfServiceAi — detect via catalog list.
      try {
        final programs =
            await ActiveProgramCatalogService().listWorkoutPrograms();
        final match = programs.where((p) => p.id == program.id).toList();
        if (match.isNotEmpty && match.first.isStarter) {
          _analysisProgramKind = SessionAnalysisProgramKind.starter;
        } else {
          _analysisProgramKind = SessionAnalysisProgramKind.unsupported;
        }
      } on Object {
        _analysisProgramKind = SessionAnalysisProgramKind.unsupported;
      }
    }
    _safeNotifyListeners();
  }

  static bool _looksLikeStarterProgram(WorkoutProgram program) {
    final name = program.name.trim();
    return name == BeginnerStarterProgramService.programDisplayName ||
        name.contains('شروع باشگاه');
  }

  void resumeSessionEditing() {
    _dayAnalysis = null;
    final generation = ++_dbSaveGeneration;
    final sessionDay = _selectedSession?.day;
    _safeNotifyListeners();
    unawaited(
      _clearPersistedDayAnalysis(
        generation: generation,
        sessionDay: sessionDay,
      ),
    );
  }

  Future<void> rememberAnalysisNarrative(String text) async {
    final current = _dayAnalysis;
    if (current == null || _isDisposed) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty || current.coachNarrative == trimmed) return;
    _dayAnalysis = current.copyWith(coachNarrative: trimmed);
    final user = GymBackend.instance.client.auth.currentUser;
    if (user == null) return;
    await SessionAnalysisStore.save(
      userId: user.id,
      date: _selectedDateOnly,
      snapshot: _dayAnalysis!,
    );
    final sessionDay = _selectedSession?.day;
    if (sessionDay == null) return;
    unawaited(
      _persistSessionToDatabase(
        sessionDay: sessionDay,
        generation: _dbSaveGeneration,
      ),
    );
  }

  Future<void> _clearPersistedDayAnalysis({
    required int generation,
    required String? sessionDay,
  }) async {
    final user = GymBackend.instance.client.auth.currentUser;
    if (user != null) {
      await SessionAnalysisStore.clear(
        userId: user.id,
        date: _selectedDateOnly,
      );
    }
    if (sessionDay == null || _isDisposed) return;
    await _persistSessionToDatabase(
      sessionDay: sessionDay,
      generation: generation,
    );
  }

  Future<void> _restoreDayAnalysis(WorkoutSessionLog sessionLog) async {
    if (!SessionAnalysisEligibility.canShowFinishCta(_analysisProgramKind) ||
        !_sessionLogHasSavedSets(sessionLog)) {
      _dayAnalysis = null;
      return;
    }
    final user = GymBackend.instance.client.auth.currentUser;
    final restored = await SessionAnalysisStore.load(
      userId: user?.id ?? '',
      date: _selectedDateOnly,
      programId: _selectedProgram?.id ?? sessionLog.programId,
      sessionDay: sessionLog.day,
      embeddedJson: sessionLog.sessionAnalysis,
    );
    if (_isDisposed) return;
    _dayAnalysis = restored;
  }

  /// Explicit finish for AI/starter programs → session analysis snapshot.
  Future<SessionAnalysisSnapshot?> finishAndBuildAnalysis() async {
    if (!canFinishAndAnalyze || _isFinishingAnalysis || _isDisposed) {
      return null;
    }
    final planned = _selectedSession;
    final program = _selectedProgram;
    if (planned == null || program == null) return null;

    _isFinishingAnalysis = true;
    _safeNotifyListeners();
    try {
      _cancelPendingAutoSaves();
      final generation = ++_dbSaveGeneration;
      await _persistSessionToDatabase(
        sessionDay: planned.day,
        generation: generation,
      );

      final user = GymBackend.instance.client.auth.currentUser;
      final userId = user?.id ?? '';
      final liveSession = WorkoutLogSessionBridge.buildSession(
        planned: planned,
        setSavedStatus: _setSavedStatus,
        controllers: _exerciseControllers,
        exerciseDetails: _exerciseDetails,
        programId: program.id,
        userId: userId.isEmpty ? null : userId,
      );

      final feedback = WorkoutLogSessionBridge.buildFeedbackMap(
        session: liveSession,
        previousByExerciseId: _previousSetsByExerciseId,
      );
      final debrief = SessionDebriefEngine.build(
        session: liveSession,
        feedbackByExerciseKey: feedback,
      );
      final observations = CoachObservationDetector.fromDebrief(debrief);

      if (userId.isNotEmpty) {
        await SessionAnalysisCompletionSignals.markCompleted(
          userId: userId,
          completedSets: liveSession.completedSets,
        );
      }

      double? bodyWeightKg;
      try {
        final profile = await SimpleProfileService.getCurrentProfile();
        bodyWeightKg = double.tryParse(profile?['weight']?.toString() ?? '');
      } on Object {
        bodyWeightKg = null;
      }

      final snapshot = SessionAnalysisAssembler.assemble(
        session: liveSession,
        programKind: _analysisProgramKind,
        debrief: debrief,
        exerciseById: Map<int, Exercise>.from(_exerciseDetails),
        feedbackByExerciseKey: feedback,
        previousByExerciseId:
            Map<int, List<PreviousExerciseSet>>.from(_previousSetsByExerciseId),
        previousLogDateByExerciseId:
            Map<int, DateTime>.from(_previousLogDateByExerciseId),
        observations: observations,
        programTitle: program.name,
        sessionDay: planned.day,
        bodyWeightKg: bodyWeightKg,
        synced: true,
      );
      _dayAnalysis = snapshot;
      if (userId.isNotEmpty) {
        await SessionAnalysisStore.save(
          userId: userId,
          date: _selectedDateOnly,
          snapshot: snapshot,
        );
      }
      await _persistSessionToDatabase(
        sessionDay: planned.day,
        generation: generation,
      );
      return snapshot;
    } finally {
      _isFinishingAnalysis = false;
      _safeNotifyListeners();
    }
  }

  ValueNotifier<int> exerciseListenable(String exerciseKey) {
    return _exerciseRevision.putIfAbsent(
      exerciseKey,
      () => ValueNotifier<int>(0),
    );
  }

  void _bumpExerciseUi(String exerciseKey, {bool bumpProgress = true}) {
    if (_isDisposed) return;
    final tick = _exerciseRevision.putIfAbsent(
      exerciseKey,
      () => ValueNotifier<int>(0),
    );
    tick.value++;
    final parent = _parentExerciseKey(exerciseKey);
    if (parent != null && parent != exerciseKey) {
      final parentTick = _exerciseRevision.putIfAbsent(
        parent,
        () => ValueNotifier<int>(0),
      );
      parentTick.value++;
    }
    if (bumpProgress) {
      sessionProgressTick.value++;
    }
  }

  String? _parentExerciseKey(String exerciseKey) {
    final session = _selectedSession;
    if (session == null) return null;
    for (final exercise in session.exercises) {
      if (exercise is! SupersetExercise) continue;
      for (final item in exercise.exercises) {
        if ('${exercise.id}_${item.exerciseId}' == exerciseKey) {
          return exercise.id;
        }
      }
    }
    return null;
  }

  String _cardKey(WorkoutExercise exercise) {
    if (exercise is NormalExercise) return exercise.exerciseId.toString();
    if (exercise is SupersetExercise) return exercise.id;
    return exercise.hashCode.toString();
  }

  WorkoutExercise? _findExerciseByCardKey(String cardKey) {
    final session = _selectedSession;
    if (session == null) return null;
    for (final exercise in session.exercises) {
      if (_cardKey(exercise) == cardKey) return exercise;
    }
    return null;
  }

  bool _isCardComplete(WorkoutExercise exercise) {
    if (exercise is NormalExercise) {
      final id = exercise.exerciseId.toString();
      final status = _setSavedStatus[id];
      final n = exercise.sets.length;
      return status != null &&
          n > 0 &&
          status.length >= n &&
          status.take(n).every((s) => s);
    }
    if (exercise is SupersetExercise) {
      if (exercise.exercises.isEmpty) return true;
      for (final item in exercise.exercises) {
        final itemId = '${exercise.id}_${item.exerciseId}';
        final status = _setSavedStatus[itemId];
        final n = item.sets.length;
        if (status == null ||
            n == 0 ||
            status.length < n ||
            status.take(n).any((s) => !s)) {
          return false;
        }
      }
      return true;
    }
    return false;
  }

  String? _firstIncompleteCardKey() {
    final session = _selectedSession;
    if (session == null) return null;
    for (final exercise in session.exercises) {
      if (!_isCardComplete(exercise)) return _cardKey(exercise);
    }
    return null;
  }

  String? _nextIncompleteCardKeyAfter(String cardKey) {
    final session = _selectedSession;
    if (session == null) return null;
    var passed = false;
    for (final exercise in session.exercises) {
      final key = _cardKey(exercise);
      if (!passed) {
        if (key == cardKey) passed = true;
        continue;
      }
      if (!_isCardComplete(exercise)) return key;
    }
    // اگر حرکت کامل‌شده اول لیست نبود، اولین ناتمام کلی
    return _firstIncompleteCardKey();
  }

  /// فقط یک حرکت ناتمام باز — بقیهٔ ناتمام‌ها و کامل‌ها بسته.
  void _applyFocusAccordion({String? preferOpen}) {
    final session = _selectedSession;
    if (session == null) return;

    String? focusKey = preferOpen;
    if (focusKey != null) {
      final preferred = _findExerciseByCardKey(focusKey);
      if (preferred == null || _isCardComplete(preferred)) {
        focusKey = null;
      }
    }
    focusKey ??= _firstIncompleteCardKey();

    for (final exercise in session.exercises) {
      final key = _cardKey(exercise);
      if (_isCardComplete(exercise)) {
        _collapsedExercises[key] = true;
      } else if (focusKey != null && key == focusKey) {
        _collapsedExercises[key] = false;
      } else {
        _collapsedExercises[key] = true;
      }
    }
  }

  /// بعد از تکمیل همهٔ ست‌های یک کارت: ببند و بعدی ناتمام را باز کن.
  void _advanceAccordionAfterComplete(String cardKey) {
    _collapsedExercises[cardKey] = true;
    _bumpExerciseUi(cardKey, bumpProgress: false);

    final next = _nextIncompleteCardKeyAfter(cardKey);
    if (next == null || next == cardKey) return;
    _collapsedExercises[next] = false;
    _bumpExerciseUi(next, bumpProgress: false);
  }

  void _maybeAutoCollapse(String exerciseKey) {
    final cardKey = _parentExerciseKey(exerciseKey) ?? exerciseKey;
    final exercise = _findExerciseByCardKey(cardKey);
    if (exercise == null || !_isCardComplete(exercise)) return;
    _advanceAccordionAfterComplete(cardKey);
  }

  /// هیت‌مپ جلسه — با کش؛ فقط وقتی لاگ عوض می‌شود دوباره حساب می‌شود.
  MuscleHeatmapSnapshot get sessionHeatmapSnapshot {
    if (_selectedSession == null) return MuscleHeatmapSnapshot.empty();
    if (!_sessionHeatmapDirty && _sessionHeatmapCache != null) {
      return _sessionHeatmapCache!;
    }
    _sessionHeatmapCache = MuscleHeatmapAggregate.fromExerciseLogs(
      _buildSavedExerciseLogsForHeatmap(),
      _exerciseDetails,
      catalogFallback: _exerciseService.cachedExercisesSync,
    );
    _sessionHeatmapDirty = false;
    return _sessionHeatmapCache!;
  }

  void _invalidateSessionHeatmap() {
    _sessionHeatmapDirty = true;
    _sessionHeatmapCache = null;
  }

  void bumpSessionHeatmapPreview() {
    if (_isDisposed) return;
    _invalidateSessionHeatmap();
    sessionHeatmapTick.value++;
  }

  DateTime get _selectedDateOnly {
    final g = _selectedDate.toGregorian();
    return DateTime(g.year, g.month, g.day);
  }

  int get _selectedDateKey => _selectedDateOnly.millisecondsSinceEpoch;

  bool get _hasLoggedSessionOnSelectedDate =>
      _loggedSessionDay != null && _loggedSessionDateKey == _selectedDateKey;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  static bool _logMatchesDate(WorkoutDailyLog log, DateTime expected) {
    return _dateOnly(log.logDate) == _dateOnly(expected);
  }

  void _bindLoggedSession(String sessionDay, DateTime logDate) {
    _loggedSessionDay = sessionDay;
    _loggedSessionDateKey = _dateOnly(logDate).millisecondsSinceEpoch;
  }

  void _clearLoggedSessionMeta() {
    _loggedSessionDay = null;
    _loggedSessionDateKey = null;
  }

  Map<int, ExercisePrRecord> get historicalPrs => _historicalPrs;
  Map<String, List<String>> get setTypes => _setTypes;
  Map<String, String> get exerciseNotes => _exerciseNotes;
  bool get isFreeWorkoutMode => _selectedProgram?.generatedBy == 'free_workout';

  String setTypeFor(String exerciseId, int setIndex) {
    final list = _setTypes[exerciseId];
    if (list == null || setIndex < 0 || setIndex >= list.length) {
      return 'normal';
    }
    return list[setIndex];
  }

  void cycleSetType(String exerciseId, int setIndex) {
    const order = ['normal', 'warmup', 'drop', 'failure'];
    final controllers = _exerciseControllers[exerciseId];
    final count = controllers?.length ?? (setIndex + 1);
    final list = _setTypes.putIfAbsent(
      exerciseId,
      () => List<String>.filled(count, 'normal', growable: true),
    );
    while (list.length <= setIndex) {
      list.add('normal');
    }
    final cur = list[setIndex];
    final nextIdx = (order.indexOf(cur) + 1) % order.length;
    list[setIndex] = order[nextIdx];
    _bumpExerciseUi(exerciseId, bumpProgress: false);

    final status = _setSavedStatus[exerciseId];
    if (status != null &&
        status.length > setIndex &&
        status[setIndex] &&
        _selectedSession != null) {
      unawaited(
        _persistSessionToDatabase(
          sessionDay: _selectedSession!.day,
          generation: _dbSaveGeneration,
        ),
      );
    }
  }

  void setExerciseNote(String exerciseId, String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      _exerciseNotes.remove(exerciseId);
    } else {
      _exerciseNotes[exerciseId] = trimmed;
    }
    _bumpExerciseUi(exerciseId, bumpProgress: false);
    if (hasAnySavedSet && _selectedSession != null) {
      unawaited(
        _persistSessionToDatabase(
          sessionDay: _selectedSession!.day,
          generation: _dbSaveGeneration,
        ),
      );
    }
  }

  ({double est1Rm, bool isNewPr, double weight, int reps})?
  evaluateExerciseBestInSession(String exerciseKey, int catalogExerciseId) {
    final controllers = _exerciseControllers[exerciseKey];
    final saved = _setSavedStatus[exerciseKey];
    if (controllers == null || saved == null) return null;

    var best1Rm = 0.0;
    var bestW = 0.0;
    var bestR = 0;
    for (var i = 0; i < controllers.length; i++) {
      if (i >= saved.length || !saved[i]) continue;
      final w = double.tryParse(controllers[i]['weight']?.text.trim() ?? '') ?? 0;
      final r = int.tryParse(controllers[i]['reps']?.text.trim() ?? '') ?? 0;
      if (w <= 0 || r <= 0) continue;
      final est = ExercisePrRecord.estimateEpley1Rm(w, r);
      if (est > best1Rm) {
        best1Rm = est;
        bestW = w;
        bestR = r;
      }
    }
    if (best1Rm <= 0) return null;
    final prev = _historicalPrs[catalogExerciseId];
    final isNewPr = prev != null && best1Rm > prev.best1RmKg + 0.05;
    return (est1Rm: best1Rm, isNewPr: isNewPr, weight: bestW, reps: bestR);
  }

  double get sessionTotalVolumeKg {
    var total = 0.0;
    for (final entry in _exerciseControllers.entries) {
      final saved = _setSavedStatus[entry.key];
      if (saved == null) continue;
      for (var i = 0; i < entry.value.length; i++) {
        if (i >= saved.length || !saved[i]) continue;
        final w =
            double.tryParse(entry.value[i]['weight']?.text.trim() ?? '') ?? 0;
        final r = int.tryParse(entry.value[i]['reps']?.text.trim() ?? '') ?? 0;
        if (w > 0 && r > 0) total += w * r;
      }
    }
    return (total * 10).roundToDouble() / 10;
  }

  int get completedExercisesCount {
    var count = 0;
    for (final status in _setSavedStatus.values) {
      if (status.any((s) => s)) count++;
    }
    return count;
  }

  List<WorkoutPrBreak> get sessionBrokenPrs {
    final session = _selectedSession;
    if (session == null) return const [];
    final out = <WorkoutPrBreak>[];
    for (final ex in session.exercises) {
      if (ex is NormalExercise) {
        final key = ex.exerciseId.toString();
        final eval = evaluateExerciseBestInSession(key, ex.exerciseId);
        if (eval != null && eval.isNewPr) {
          final name = _exerciseDetails[ex.exerciseId]?.name ?? ex.tag;
          out.add(
            WorkoutPrBreak(
              exerciseName: name.isNotEmpty ? name : 'حرکت #${ex.exerciseId}',
              weightKg: eval.weight,
              reps: eval.reps,
              est1RmKg: eval.est1Rm,
            ),
          );
        }
      } else if (ex is SupersetExercise) {
        for (final item in ex.exercises) {
          final key = '${ex.id}_${item.exerciseId}';
          final eval = evaluateExerciseBestInSession(key, item.exerciseId);
          if (eval != null && eval.isNewPr) {
            final name = _exerciseDetails[item.exerciseId]?.name ?? ex.tag;
            out.add(
              WorkoutPrBreak(
                exerciseName:
                    name.isNotEmpty ? name : 'حرکت #${item.exerciseId}',
                weightKg: eval.weight,
                reps: eval.reps,
                est1RmKg: eval.est1Rm,
              ),
            );
          }
        }
      }
    }
    return out;
  }

  Future<void> _loadHistoricalPrs() async {
    try {
      final prs = await AthleteHubService.instance.getExercisePrs();
      if (_isDisposed) return;
      _historicalPrs = prs;
      _safeNotifyListeners();
    } catch (_) {}
  }

  Future<void> startFreeWorkout() async {
    final user = GymBackend.instance.client.auth.currentUser;
    final dateIso = _selectedDateOnly.toIso8601String().substring(0, 10);
    final freeSession = WorkoutSession(
      day: 'تمرین آزاد',
      exercises: <WorkoutExercise>[],
    );
    _selectedProgram = WorkoutProgram(
      id: 'free_workout_$dateIso',
      name: 'تمرین آزاد',
      userId: user?.id,
      sessions: <WorkoutSession>[freeSession],
      generatedBy: 'free_workout',
    );
    _analysisProgramKind = SessionAnalysisProgramKind.unsupported;
    _isLoadingTodayLog = false;
    await onSessionSelected(freeSession, startFresh: true);
    if (user != null) {
      await _hydrateFreeWorkoutFromTodayLog(user.id);
    }
    _safeNotifyListeners();
  }

  Future<void> _hydrateFreeWorkoutFromTodayLog(String userId) async {
    try {
      final existing = await _workoutLogService.getDailyLogByDate(
        userId,
        _selectedDateOnly,
        preferRemote: false,
      );
      if (existing == null || _selectedSession == null || _isDisposed) return;
      final matched = existing.sessions
          .where((s) => s.day == 'تمرین آزاد')
          .toList();
      if (matched.isEmpty) return;
      final sessionLog = matched.first;
      for (final exLog in sessionLog.exercises) {
        if (exLog is NormalExerciseLog) {
          final sets = List.generate(
            exLog.sets.isEmpty ? 3 : exLog.sets.length,
            (_) => ExerciseSet(reps: 10, weight: 0),
          );
          _selectedSession!.exercises.add(
            NormalExercise(
              exerciseId: exLog.exerciseId,
              tag: exLog.exerciseName,
              style: exLog.style == 'setsTime'
                  ? ExerciseStyle.setsTime
                  : ExerciseStyle.setsReps,
              sets: sets,
              note: exLog.note,
            ),
          );
        } else if (exLog is SupersetExerciseLog) {
          for (final item in exLog.exercises) {
            final sets = List.generate(
              item.sets.isEmpty ? 3 : item.sets.length,
              (_) => ExerciseSet(reps: 10, weight: 0),
            );
            _selectedSession!.exercises.add(
              NormalExercise(
                exerciseId: item.exerciseId,
                tag: item.exerciseName,
                style: ExerciseStyle.setsReps,
                sets: sets,
              ),
            );
          }
        }
      }
      if (_selectedSession!.exercises.isNotEmpty) {
        initExerciseControllers();
        await loadExerciseDetails();
        await loadSavedDataForSession(_selectedSession!);
        await _loadPreviousExercisePerformance();
      }
    } catch (_) {}
  }

  Future<void> addExerciseToSession(Exercise exercise) async {
    final session = _selectedSession;
    if (session == null) return;
    final existingKey = exercise.id.toString();
    if (_exerciseControllers.containsKey(existingKey)) {
      _collapsedExercises[existingKey] = false;
      _bumpExerciseUi(existingKey, bumpProgress: false);
      return;
    }
    _exerciseDetails[exercise.id] = exercise;
    final newEx = NormalExercise(
      exerciseId: exercise.id,
      tag: exercise.name,
      style: ExerciseStyle.setsReps,
      sets: [
        ExerciseSet(reps: 10, weight: 0),
        ExerciseSet(reps: 10, weight: 0),
        ExerciseSet(reps: 10, weight: 0),
      ],
    );
    session.exercises.add(newEx);
    _initNormalExerciseControllers(newEx);
    _collapsedExercises[existingKey] = false;
    await _loadPreviousExercisePerformance();
    bumpSessionHeatmapPreview();
    _safeNotifyListeners();
  }

  void addSetToNormalExercise(NormalExercise exercise) {
    final exerciseId = exercise.exerciseId.toString();
    final lastSet = exercise.sets.isNotEmpty
        ? exercise.sets.last
        : ExerciseSet(reps: 10, weight: 0);
    exercise.sets.add(
      ExerciseSet(
        reps: lastSet.reps,
        weight: lastSet.weight,
        timeSeconds: lastSet.timeSeconds,
      ),
    );
    final index = exercise.sets.length - 1;
    final weightController = TextEditingController();
    final repsController = TextEditingController();
    final timeController = TextEditingController();
    final rpeController = TextEditingController();
    final setKey = '$exerciseId-$index';
    weightController.addListener(
      () => scheduleAutoSave(setKey, exerciseId, index),
    );
    repsController.addListener(
      () => scheduleAutoSave(setKey, exerciseId, index),
    );
    timeController.addListener(
      () => scheduleAutoSave(setKey, exerciseId, index),
    );
    rpeController.addListener(
      () => scheduleAutoSave(setKey, exerciseId, index),
    );
    _exerciseControllers.putIfAbsent(exerciseId, () => []).add({
      'weight': weightController,
      'reps': repsController,
      'time': timeController,
      'rpe': rpeController,
    });
    _setSavedStatus.putIfAbsent(exerciseId, () => []).add(false);
    _exerciseFocusNodes.putIfAbsent(exerciseId, () => []).add({
      'weight': FocusNode(),
      'reps': FocusNode(),
      'time': FocusNode(),
      'rpe': FocusNode(),
    });
    _bumpExerciseUi(exerciseId);
    _safeNotifyListeners();
  }

  Future<void> initialize({bool startFreeMode = false}) async {
    final user = GymBackend.instance.client.auth.currentUser;
    if (user != null) {
      unawaited(_workoutLogService.syncDirtyLogs(user.id));
    }
    unawaited(_loadHistoricalPrs());
    if (startFreeMode) {
      await startFreeWorkout();
      return;
    }
    await loadActiveProgram();
    await refreshAnalysisEligibility();
    final bounds = logDateBounds;
    final date = bounds?.clampJalali(_selectedDate) ?? _selectedDate;
    await checkLogForDate(date);
  }

  Future<void> loadActiveProgram() async {
    try {
      final state = await _activeProgramService.getActiveProgramState();
      final String? activeProgramId = state?['active_program_id'] as String?;
      if (activeProgramId == null) {
        _selectedProgram = null;
        _selectedSession = null;
        _analysisProgramKind = SessionAnalysisProgramKind.unsupported;
        _safeNotifyListeners();
        return;
      }

      final program = await _workoutProgramService.getProgramById(
        activeProgramId,
      );
      _selectedProgram = program;
      _selectedSession = null;
      await refreshAnalysisEligibility();
      _safeNotifyListeners();

      if (program != null && program.sessions.isNotEmpty) {
        _preloadFirstSessionExercises(program.sessions.first);
      }
    } catch (_) {
      _selectedProgram = null;
      _selectedSession = null;
      _analysisProgramKind = SessionAnalysisProgramKind.unsupported;
      _safeNotifyListeners();
    }
  }

  /// پیش‌بارگذاری تمرینات یک سشن در پس‌زمینه (غیرمسدودکننده)
  void _preloadFirstSessionExercises(WorkoutSession session) {
    // اجرا در پس‌زمینه بدون انتظار
    Future.microtask(() async {
      // چک کردن dispose قبل از شروع
      if (_isDisposed) return;

      final exerciseIds = <int>{};
      for (final exercise in session.exercises) {
        if (_isDisposed) return;
        if (exercise is NormalExercise) {
          exerciseIds.add(exercise.exerciseId);
        } else if (exercise is SupersetExercise) {
          for (final item in exercise.exercises) {
            exerciseIds.add(item.exerciseId);
          }
        }
      }

      if (_isDisposed) return;

      // فقط تمریناتی که هنوز بارگذاری نشده‌اند
      final idsToLoad = exerciseIds
          .where((id) => !_exerciseDetails.containsKey(id))
          .toList();

      if (idsToLoad.isEmpty || _isDisposed) return;

      // استفاده از getExercises برای استفاده از کش
      try {
        final allExercises = await _exerciseService.getExercises(
          includeUserData: false,
        );
        if (_isDisposed) return;

        final exerciseMap = {for (final ex in allExercises) ex.id: ex};

        for (final id in idsToLoad) {
          if (_isDisposed) return;
          final exercise = exerciseMap[id];
          if (exercise != null) {
            _exerciseDetails[id] = exercise;
          }
        }
        // notifyListeners را صدا نزن چون در پس‌زمینه است
      } catch (_) {
        // Silently fail - preload is optional
      }
    });
  }

  void toggleExerciseCollapse(String exerciseId) {
    _collapsedExercises[exerciseId] =
        !(_collapsedExercises[exerciseId] ?? false);
    _bumpExerciseUi(exerciseId, bumpProgress: false);
  }

  Future<void> loadExerciseDetails() async {
    if (_selectedSession == null) return;

    final exerciseIds = <int>{};
    for (final exercise in _selectedSession!.exercises) {
      if (exercise is NormalExercise) {
        exerciseIds.add(exercise.exerciseId);
      } else if (exercise is SupersetExercise) {
        for (final item in exercise.exercises) {
          exerciseIds.add(item.exerciseId);
        }
      }
    }

    // فیلتر کردن ID هایی که هنوز بارگذاری نشده‌اند
    final idsToLoad = exerciseIds
        .where((id) => !_exerciseDetails.containsKey(id))
        .toList();

    if (idsToLoad.isEmpty) {
      _refreshAllExerciseCoachFeedback();
      bumpSessionHeatmapPreview();
      _safeNotifyListeners();
      return;
    }

    // بارگذاری تمرین‌های اختصاصی مربی برنامه (اگر برنامه توسط مربی ساخته شده باشد)
    if (_selectedProgram?.trainerId != null &&
        _selectedProgram!.trainerId!.isNotEmpty) {
      try {
        final customExerciseService = CustomExerciseService();
        // دریافت تمرین‌های اختصاصی مربی برنامه
        final trainerCustomExercises = await customExerciseService
            .getTrainerExercisesById(_selectedProgram!.trainerId!);

        // تبدیل CustomExercise به Exercise و اضافه کردن به exerciseDetails
        final trainerExercises = await customExerciseService
            .customExercisesToExercises(trainerCustomExercises);

        for (final exercise in trainerExercises) {
          if (idsToLoad.contains(exercise.id) &&
              !_exerciseDetails.containsKey(exercise.id)) {
            _exerciseDetails[exercise.id] = exercise;
            debugPrint(
              '✅ تمرین اختصاصی مربی بارگذاری شد: ${exercise.name} (ID: ${exercise.id})',
            );
          }
        }
      } catch (e) {
        debugPrint('⚠️ خطا در بارگذاری تمرین‌های اختصاصی مربی: $e');
        // ادامه می‌دهیم حتی اگر خطا رخ داد
      }
    }

    // فیلتر مجدد ID هایی که هنوز بارگذاری نشده‌اند
    final remainingIdsToLoad = idsToLoad
        .where((id) => !_exerciseDetails.containsKey(id))
        .toList();

    if (remainingIdsToLoad.isEmpty) {
      _refreshAllExerciseCoachFeedback();
      bumpSessionHeatmapPreview();
      _safeNotifyListeners();
      return;
    }

    // استراتژی بهینه: اگر تعداد تمرینات کم است، از getExercises استفاده کن
    // و اگر زیاد است، بارگذاری موازی انجام بده
    if (remainingIdsToLoad.length <= 5) {
      // برای تعداد کم، بارگذاری موازی سریع‌تر است
      final futures = remainingIdsToLoad.map((id) async {
        if (_isDisposed) return;
        try {
          final exercise = await _exerciseService.getExerciseById(id);
          if (exercise != null && !_isDisposed) {
            _exerciseDetails[id] = exercise;
          }
        } catch (_) {
          // Silently handle error
        }
      });

      await Future.wait(futures);
    } else {
      // برای تعداد زیاد، از getExercises استفاده کن (از کش استفاده می‌کند)
      try {
        final allExercises = await _exerciseService.getExercises(
          includeUserData: false,
        );
        if (_isDisposed) return;

        final exerciseMap = {for (final ex in allExercises) ex.id: ex};

        for (final id in remainingIdsToLoad) {
          if (_isDisposed) return;
          final exercise = exerciseMap[id];
          if (exercise != null) {
            _exerciseDetails[id] = exercise;
          }
        }
      } catch (_) {
        if (_isDisposed) return;
        // اگر getExercises خطا داد، به روش موازی برگرد
        final futures = remainingIdsToLoad.map((id) async {
          if (_isDisposed) return;
          try {
            final exercise = await _exerciseService.getExerciseById(id);
            if (exercise != null && !_isDisposed) {
              _exerciseDetails[id] = exercise;
            }
          } catch (_) {
            // Silently handle error
          }
        });

        await Future.wait(futures);
      }
    }

    _refreshAllExerciseCoachFeedback();
    bumpSessionHeatmapPreview();
    _safeNotifyListeners();
  }

  void initExerciseControllers() {
    _isLoadingData = true;
    disposeControllers();
    _collapsedExercises.clear();

    if (_selectedSession == null) {
      _isLoadingData = false;
      return;
    }

    for (final exercise in _selectedSession!.exercises) {
      if (exercise is NormalExercise) {
        _initNormalExerciseControllers(exercise);
      } else if (exercise is SupersetExercise) {
        _initSupersetExerciseControllers(exercise);
      }
    }

    // جلسه تازه / قبل از لود لاگ: فقط اولین ناتمام باز
    _applyFocusAccordion();
  }

  void _disposeControllersForKey(String exerciseId) {
    final existingControllers = _exerciseControllers.remove(exerciseId);
    if (existingControllers != null) {
      for (final map in existingControllers) {
        for (final c in map.values) {
          c.dispose();
        }
      }
    }
    final existingNodes = _exerciseFocusNodes.remove(exerciseId);
    if (existingNodes != null) {
      for (final map in existingNodes) {
        for (final n in map.values) {
          n.dispose();
        }
      }
    }
  }

  void _initNormalExerciseControllers(NormalExercise exercise) {
    final exerciseId = exercise.exerciseId.toString();
    final sets = exercise.sets.length;

    _disposeControllersForKey(exerciseId);
    _exerciseControllers[exerciseId] = [];
    _setSavedStatus[exerciseId] = [];
    _exerciseFocusNodes[exerciseId] = [];

    for (int i = 0; i < sets; i++) {
      final weightController = TextEditingController();
      final repsController = TextEditingController();
      final timeController = TextEditingController();
      final rpeController = TextEditingController();

      final repsFocusNode = FocusNode();
      final timeFocusNode = FocusNode();
      final weightFocusNode = FocusNode();
      final rpeFocusNode = FocusNode();

      final setKey = '$exerciseId-$i';
      weightController.addListener(
        () => scheduleAutoSave(setKey, exerciseId, i),
      );
      repsController.addListener(() => scheduleAutoSave(setKey, exerciseId, i));
      timeController.addListener(() => scheduleAutoSave(setKey, exerciseId, i));
      rpeController.addListener(() => scheduleAutoSave(setKey, exerciseId, i));

      _exerciseControllers[exerciseId]!.add({
        'weight': weightController,
        'reps': repsController,
        'time': timeController,
        'rpe': rpeController,
      });
      _setSavedStatus[exerciseId]!.add(false);
      _exerciseFocusNodes[exerciseId]!.add({
        'weight': weightFocusNode,
        'reps': repsFocusNode,
        'time': timeFocusNode,
        'rpe': rpeFocusNode,
      });
    }
  }

  void _initSupersetExerciseControllers(SupersetExercise exercise) {
    for (final item in exercise.exercises) {
      final exerciseId = '${exercise.id}_${item.exerciseId}';
      final sets = item.sets.length;

      _disposeControllersForKey(exerciseId);
      _exerciseControllers[exerciseId] = [];
      _setSavedStatus[exerciseId] = [];
      _exerciseFocusNodes[exerciseId] = [];

      for (int i = 0; i < sets; i++) {
        final weightController = TextEditingController();
        final repsController = TextEditingController();
        final timeController = TextEditingController();
        final rpeController = TextEditingController();

        final repsFocusNode = FocusNode();
        final timeFocusNode = FocusNode();
        final weightFocusNode = FocusNode();
        final rpeFocusNode = FocusNode();

        final setKey = '$exerciseId-$i';
        weightController.addListener(
          () => scheduleAutoSave(setKey, exerciseId, i),
        );
        repsController.addListener(
          () => scheduleAutoSave(setKey, exerciseId, i),
        );
        timeController.addListener(
          () => scheduleAutoSave(setKey, exerciseId, i),
        );
        rpeController.addListener(
          () => scheduleAutoSave(setKey, exerciseId, i),
        );

        _exerciseControllers[exerciseId]!.add({
          'weight': weightController,
          'reps': repsController,
          'time': timeController,
          'rpe': rpeController,
        });
        _setSavedStatus[exerciseId]!.add(false);
        _exerciseFocusNodes[exerciseId]!.add({
          'weight': weightFocusNode,
          'reps': repsFocusNode,
          'time': timeFocusNode,
          'rpe': rpeFocusNode,
        });
      }
    }
  }

  void disposeControllers() {
    for (final exerciseControllers in _exerciseControllers.values) {
      for (final setControllers in exerciseControllers) {
        for (final controller in setControllers.values) {
          controller.dispose();
        }
      }
    }
    _exerciseControllers.clear();
    _setSavedStatus.clear();
    _exerciseCoachFeedback.clear();

    for (final exerciseFocusNodes in _exerciseFocusNodes.values) {
      for (final setFocusNodes in exerciseFocusNodes) {
        for (final focusNode in setFocusNodes.values) {
          focusNode.dispose();
        }
      }
    }
    _exerciseFocusNodes.clear();
  }

  void scheduleAutoSave(String setKey, String exerciseId, int setIndex) {
    if (_isLoadingData || _suppressAutoSave) return;

    // فقط ستِ از قبل ثبت‌شده با ویرایش زنده آپدیت می‌شود — تیک = ثبت اولیه
    final saved = _setSavedStatus[exerciseId];
    final isSaved =
        saved != null && saved.length > setIndex && saved[setIndex];
    if (!isSaved) return;

    _autoSaveTimers[setKey]?.cancel();

    final controllers = _exerciseControllers[exerciseId];
    if (controllers == null || controllers.length <= setIndex) return;

    final setControllers = controllers[setIndex];
    final weight = setControllers['weight']?.text.trim() ?? '';
    final reps = setControllers['reps']?.text.trim() ?? '';
    final time = setControllers['time']?.text.trim() ?? '';

    if (weight.isEmpty && reps.isEmpty && time.isEmpty) {
      _autoSaveTimers[setKey] = Timer(const Duration(milliseconds: 450), () {
        unawaited(clearSet(exerciseId, setIndex));
      });
      return;
    }

    _heatmapPreviewTimers[setKey]?.cancel();
    _heatmapPreviewTimers.remove(setKey);

    _autoSaveTimers[setKey] = Timer(const Duration(milliseconds: 500), () {
      saveSet(exerciseId, setIndex);
    });
  }

  /// پد باز → تایپ فقط UI؛ ذخیره فقط با تیک/ثبت صریح.
  void setSuppressAutoSave(bool suppress) {
    _suppressAutoSave = suppress;
    if (!suppress) return;
    for (final timer in _autoSaveTimers.values) {
      timer.cancel();
    }
    _autoSaveTimers.clear();
  }

  /// لغو ثبت یک ست (آن‌چک؛ مقادیر فیلدها دست نخورده می‌مانند).
  Future<void> clearSet(String exerciseId, int setIndex) async {
    final savedStatus = _setSavedStatus[exerciseId];
    final wasSaved =
        savedStatus != null &&
        savedStatus.length > setIndex &&
        savedStatus[setIndex];

    if (savedStatus != null && savedStatus.length > setIndex) {
      savedStatus[setIndex] = false;
    }

    // اگر کامل بود و بسته شده، دوباره باز کن و تمرکز را روی همین بگذار
    final cardKey = _parentExerciseKey(exerciseId) ?? exerciseId;
    if (_collapsedExercises[cardKey] == true) {
      _applyFocusAccordion(preferOpen: cardKey);
    } else {
      _collapsedExercises[cardKey] = false;
    }

    bumpSessionHeatmapPreview();
    _refreshExerciseCoachFeedback(exerciseId, notify: false);
    _bumpExerciseUi(exerciseId);

    if (!wasSaved || _selectedSession == null) return;

    final sessionDay = _selectedSession!.day;
    final generation = _dbSaveGeneration;
    await _persistSessionToDatabase(
      sessionDay: sessionDay,
      generation: generation,
    );
  }

  Future<void> saveSet(String exerciseId, int setIndex) async {
    final savedStatus = _setSavedStatus[exerciseId];
    final wasSaved =
        savedStatus != null &&
        savedStatus.length > setIndex &&
        savedStatus[setIndex];
    try {
      final controllers = _exerciseControllers[exerciseId]![setIndex];
      final weightText = controllers['weight']?.text.trim() ?? '';
      final repsText = controllers['reps']?.text.trim() ?? '';
      final timeText = controllers['time']?.text.trim() ?? '';
      final weight = weightText.isNotEmpty
          ? (double.tryParse(weightText) ?? 0.0)
          : 0.0;
      final reps = repsText.isNotEmpty ? (int.tryParse(repsText) ?? 0) : 0;
      final timeSeconds = timeText.isNotEmpty
          ? (int.tryParse(timeText) ?? 0)
          : 0;

      final hasWork = (reps > 0) || (timeSeconds > 0) || (weight > 0);
      if (!hasWork) {
        await clearSet(exerciseId, setIndex);
        return;
      }

      if (savedStatus != null && savedStatus.length > setIndex) {
        savedStatus[setIndex] = true;
      }

      bumpSessionHeatmapPreview();
      _refreshExerciseCoachFeedback(exerciseId, notify: false);
      if (!wasSaved) {
        _maybeAutoCollapse(exerciseId);
      }
      _bumpExerciseUi(exerciseId);

      final session = _selectedSession;
      if (session == null) return;
      final sessionDay = session.day;
      final generation = _dbSaveGeneration;
      await _saveSetToDatabase(
        exerciseId,
        setIndex,
        weight,
        reps,
        timeSeconds,
        sessionDay: sessionDay,
        generation: generation,
      );
    } catch (e) {
      debugPrint('Error auto-saving set: $e');
      if (savedStatus != null && savedStatus.length > setIndex && !wasSaved) {
        savedStatus[setIndex] = false;
        _refreshExerciseCoachFeedback(exerciseId, notify: false);
        _bumpExerciseUi(exerciseId);
      }
    }
  }

  /// آن‌چک دستی: فقط وضعیت ثبت برداشته می‌شود؛ مقادیر فیلدها می‌مانند.
  Future<void> unsaveSet(String exerciseId, int setIndex) async {
    await clearSet(exerciseId, setIndex);
  }

  void _refreshAllExerciseCoachFeedback() {
    _exerciseCoachFeedback.clear();
    if (_selectedProgram?.isSelfServiceAi != true) return;
    for (final exerciseKey in _exerciseControllers.keys) {
      _refreshExerciseCoachFeedback(exerciseKey, notify: false);
    }
  }

  void _refreshExerciseCoachFeedback(String exerciseKey, {bool notify = true}) {
    if (_isDisposed) return;

    // نکته مربی فقط برای برنامه‌های هوش مصنوعی / شروع باشگاه
    if (_selectedProgram?.isSelfServiceAi != true) {
      _exerciseCoachFeedback.remove(exerciseKey);
      if (notify) _bumpExerciseUi(exerciseKey, bumpProgress: false);
      return;
    }

    final resolved = _resolveExerciseForCoachFeedback(exerciseKey);
    final controllers = _exerciseControllers[exerciseKey];
    final savedStatus = _setSavedStatus[exerciseKey];
    if (resolved == null || controllers == null || savedStatus == null) {
      _exerciseCoachFeedback.remove(exerciseKey);
      if (notify) _bumpExerciseUi(exerciseKey, bumpProgress: false);
      return;
    }

    final details = _exerciseDetails[resolved.exerciseId];
    final previous = _previousSetsByExerciseId[resolved.exerciseId];
    final feedback = WorkoutExerciseCoachFeedbackEngine.fromControllers(
      prescription: resolved.sets,
      setValues: controllers
          .map(
            (setControllers) => <String, String>{
              'weight': setControllers['weight']?.text.trim() ?? '',
              'reps': setControllers['reps']?.text.trim() ?? '',
              'time': setControllers['time']?.text.trim() ?? '',
              'rpe': setControllers['rpe']?.text.trim() ?? '',
            },
          )
          .toList(),
      savedStatus: savedStatus,
      style: resolved.style,
      formTipSource: WorkoutExerciseCoachFeedbackEngine.resolveFormTipSource(
        tips: details?.tips ?? const <String>[],
        programNote: resolved.note,
      ),
      previousSets: previous,
    );

    if (feedback == null) {
      _exerciseCoachFeedback.remove(exerciseKey);
    } else {
      _exerciseCoachFeedback[exerciseKey] = feedback;
    }
    if (notify) _bumpExerciseUi(exerciseKey, bumpProgress: false);
  }

  ({int exerciseId, List<ExerciseSet> sets, ExerciseStyle style, String? note})?
  _resolveExerciseForCoachFeedback(String exerciseKey) {
    final session = _selectedSession;
    if (session == null) return null;

    for (final exercise in session.exercises) {
      if (exercise is NormalExercise) {
        if (exercise.exerciseId.toString() == exerciseKey) {
          return (
            exerciseId: exercise.exerciseId,
            sets: exercise.sets,
            style: exercise.style,
            note: exercise.note,
          );
        }
      } else if (exercise is SupersetExercise) {
        for (final item in exercise.exercises) {
          final itemId = '${exercise.id}_${item.exerciseId}';
          if (itemId == exerciseKey) {
            return (
              exerciseId: item.exerciseId,
              sets: item.sets,
              style: item.style,
              note: exercise.note,
            );
          }
        }
      }
    }
    return null;
  }

  Future<void> _saveSetToDatabase(
    String exerciseId,
    int setIndex,
    double weight,
    int reps,
    int timeSeconds, {
    required String sessionDay,
    required int generation,
  }) async {
    // وزن/تکرار/زمان از کنترلرها در _buildCurrentSessionLog خوانده می‌شوند.
    await _persistSessionToDatabase(
      sessionDay: sessionDay,
      generation: generation,
    );
  }

  /// تخلیه تمام تایمرهای auto-save و انتظار برای تکمیل صف ذخیره قبل از تغییر صفحه یا جلسه
  Future<void> flushPendingSaves() async {
    if (_isDisposed) return;
    final pendingKeys = _autoSaveTimers.keys.toList();
    for (final timer in _autoSaveTimers.values) {
      timer.cancel();
    }
    _autoSaveTimers.clear();

    if (pendingKeys.isNotEmpty && _selectedSession != null) {
      for (final key in pendingKeys) {
        final dash = key.lastIndexOf('-');
        if (dash <= 0) continue;
        final exerciseId = key.substring(0, dash);
        final setIndex = int.tryParse(key.substring(dash + 1));
        if (setIndex != null) {
          final status = _setSavedStatus[exerciseId];
          if (status != null && status.length > setIndex && status[setIndex]) {
            await saveSet(exerciseId, setIndex);
          }
        }
      }
    }
    try {
      await _saveQueue;
    } catch (_) {}
  }

  /// عکس‌برداری فوری از ست‌های ثبت‌شده و ذخیره در پس‌زمینه بدون مسدود کردن دکمه Back.
  /// حتی بعد از dispose شدن کنترلرها، دادهٔ عکس‌برداری‌شده امن ذخیره می‌شود.
  void persistSnapshotBeforeExit() {
    if (_isDisposed) return;
    final hasPendingAutoSaves = _autoSaveTimers.isNotEmpty;
    for (final timer in _autoSaveTimers.values) {
      timer.cancel();
    }
    _autoSaveTimers.clear();
    if (!hasPendingAutoSaves) return;

    final user = GymBackend.instance.client.auth.currentUser;
    if (user == null ||
        _selectedProgram == null ||
        _selectedSession == null ||
        !isLogDateAllowed(_selectedDate) ||
        !hasAnySavedSet) {
      return;
    }

    final snapshotSession = _buildCurrentSessionLog();
    final selectedDate = _selectedDateOnly;
    final logService = _workoutLogService;
    unawaited(
      Future<void>(() async {
        try {
          final existing = await logService.getDailyLogByDate(
            user.id,
            selectedDate,
            preferRemote: false,
          );
          if (existing != null) {
            if (!WorkoutDayIdentity.canUpsertSession(
              existing: existing,
              incoming: snapshotSession,
            )) {
              return;
            }
            final merged = WorkoutDailyLog(
              id: existing.id,
              userId: existing.userId,
              logDate: existing.logDate,
              sessions: [snapshotSession],
              createdAt: existing.createdAt,
              updatedAt: DateTime.now(),
            );
            await logService.updateDailyLog(merged);
          } else {
            final created = WorkoutDailyLog(
              userId: user.id,
              logDate: selectedDate,
              sessions: [snapshotSession],
            );
            await logService.saveDailyLog(created);
          }
        } catch (e) {
          debugPrint('Background exit snapshot save error: $e');
        }
      }),
    );
  }
  Future<void> _persistSessionToDatabase({
    required String sessionDay,
    required int generation,
  }) {
    final next = _saveQueue.then(
      (_) => _persistSessionToDatabaseSerialized(
        sessionDay: sessionDay,
        generation: generation,
      ),
    );
    _saveQueue = next.catchError((_) {});
    return next;
  }

  Future<void> _persistSessionToDatabaseSerialized({
    required String sessionDay,
    required int generation,
  }) async {
    try {
      if (!_isDbSaveStillValid(generation, sessionDay)) return;
      if (!isLogDateAllowed(_selectedDate)) return;

      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null ||
          _selectedProgram == null ||
          _selectedSession == null) {
        return;
      }

      final selectedDateTime = _selectedDateOnly;

      final existingDailyLog = await _workoutLogService.getDailyLogByDate(
        user.id,
        selectedDateTime,
        preferRemote: false,
      );

      if (!_isDbSaveStillValid(generation, sessionDay)) return;

      if (existingDailyLog != null) {
        await _updateExistingLog(
          existingDailyLog,
          sessionDay: sessionDay,
          generation: generation,
        );
      } else {
        await _createNewProgramLog(
          sessionDay: sessionDay,
          generation: generation,
        );
      }

      if (!_isDbSaveStillValid(generation, sessionDay)) return;

      final programId = _selectedProgram!.id;
      if (programId.isNotEmpty &&
          !programId.startsWith('free_workout_') &&
          !_markedProgramUsedIds.contains(programId)) {
        _markedProgramUsedIds.add(programId);
        unawaited(_markProgramUsedInBackground(programId));
      }
      unawaited(RankingTrackerHelper().trackWorkoutLog());
      unawaited(AchievementHooks.unlockOnce('log_exercise'));
    } catch (e) {
      debugPrint('Error persisting session log: $e');
    }
  }

  Future<void> _markProgramUsedInBackground(String programId) async {
    try {
      await GymBackend.instance.client
          .from('workout_programs')
          .update({'is_used': true})
          .eq('id', programId)
          .eq('is_used', false);
      final programRow = await GymBackend.instance.client
          .from('workout_programs')
          .select('first_used_at, is_used')
          .eq('id', programId)
          .maybeSingle();
      if (programRow != null && programRow['first_used_at'] == null) {
        await GymBackend.instance.client
            .from('workout_programs')
            .update({'first_used_at': DateTime.now().toIso8601String()})
            .eq('id', programId);
      }
    } catch (_) {
      _markedProgramUsedIds.remove(programId);
    }
  }
  Future<void> _updateExistingLog(
    WorkoutDailyLog dailyLog, {
    required String sessionDay,
    required int generation,
  }) async {
    try {
      if (!_isDbSaveStillValid(generation, sessionDay)) return;

      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null || _selectedSession == null) return;

      final activeDay = sessionDay;
      final incoming = _buildCurrentSessionLog();
      if (!WorkoutDayIdentity.canUpsertSession(
        existing: dailyLog,
        incoming: incoming,
      )) {
        debugPrint(
          'Day workout identity conflict — refuse dashboard save '
          '(existing program/day differs from active selection).',
        );
        return;
      }

      var activeFound = false;
      final updatedSessions = <WorkoutSessionLog>[];
      for (final session in dailyLog.sessions) {
        final sameDay = session.day == activeDay;
        final sessionProgram = session.programId?.trim() ?? '';
        final selectedProgram = _selectedProgram?.id.trim() ?? '';
        final sameProgram = sessionProgram.isEmpty ||
            selectedProgram.isEmpty ||
            sessionProgram == selectedProgram;
        if (sameDay && sameProgram) {
          activeFound = true;
          updatedSessions.add(
            _buildCurrentSessionLog(existingId: session.id),
          );
        } else if (!sessionHasMeaningfulSets(session)) {
          // Drop empty shells so they cannot become a second identity.
          continue;
        } else {
          // Should be unreachable when canUpsertSession is true.
          updatedSessions.add(session);
        }
      }

      if (!activeFound) {
        updatedSessions
          ..clear()
          ..add(incoming);
      } else if (updatedSessions.length > 1) {
        // Collapse to the active identity only.
        final active = updatedSessions.firstWhere(
          (s) => s.day == activeDay,
          orElse: () => incoming,
        );
        updatedSessions
          ..clear()
          ..add(active);
      }

      final updatedDailyLog = WorkoutDailyLog(
        id: dailyLog.id,
        userId: dailyLog.userId,
        logDate: dailyLog.logDate,
        sessions: updatedSessions,
        createdAt: dailyLog.createdAt,
        updatedAt: DateTime.now(),
      );

      await _workoutLogService.updateDailyLog(updatedDailyLog);

      if (!_isDbSaveStillValid(generation, sessionDay)) return;

      _hasTodayLog = updatedSessions.isNotEmpty;
      _bindLoggedSession(activeDay, _selectedDateOnly);
    } catch (e) {
      debugPrint('Error updating existing log: $e');
    }
  }

  Future<void> _createNewProgramLog({
    required String sessionDay,
    required int generation,
  }) async {
    if (!_isDbSaveStillValid(generation, sessionDay)) return;

    final user = GymBackend.instance.client.auth.currentUser;
    if (user == null || _selectedProgram == null || _selectedSession == null) {
      return;
    }

    final selectedDateTime = _selectedDateOnly;

    final sessionLog = WorkoutSessionLog(
      id: const Uuid().v4(),
      day: sessionDay,
      exercises: _buildExerciseLogs(),
      notes: _selectedSession!.notes,
      programId: _selectedProgram?.id,
      sessionAnalysis: _dayAnalysisJson,
    );

    final dailyLog = WorkoutDailyLog(
      userId: user.id,
      logDate: selectedDateTime,
      sessions: [sessionLog],
    );

    await _workoutLogService.saveDailyLog(dailyLog);

    if (!_isDbSaveStillValid(generation, sessionDay)) return;

    _hasTodayLog = true;
    _bindLoggedSession(sessionDay, selectedDateTime);
  }

  List<WorkoutExerciseLog> _buildExerciseLogs() {
    final exercises = <WorkoutExerciseLog>[];

    for (final exercise in _selectedSession!.exercises) {
      if (exercise is NormalExercise) {
        final sets = _buildSetLogs(exercise.exerciseId.toString());
        final exerciseDetails = _exerciseDetails[exercise.exerciseId];
        // استفاده از tag اگر exerciseDetails موجود نباشد
        final exerciseName =
            exerciseDetails?.name ??
            (exercise.tag.isNotEmpty ? exercise.tag : 'تمرین ناشناخته');
        final customNote = _exerciseNotes[exercise.exerciseId.toString()];
        exercises.add(
          NormalExerciseLog(
            id: const Uuid().v4(),
            exerciseId: exercise.exerciseId,
            exerciseName: exerciseName,
            tag: exercise.tag,
            style: exercise.style.toString().split('.').last,
            sets: sets,
            note: (customNote != null && customNote.isNotEmpty)
                ? customNote
                : exercise.note,
          ),
        );
      } else if (exercise is SupersetExercise) {
        final supersetExercises = <SupersetItemLog>[];
        for (final item in exercise.exercises) {
          final itemId = '${exercise.id}_${item.exerciseId}';
          final sets = _buildSetLogs(itemId);
          final exerciseDetails = _exerciseDetails[item.exerciseId];
          // استفاده از tag superset اگر exerciseDetails موجود نباشد
          final exerciseName =
              exerciseDetails?.name ??
              (exercise.tag.isNotEmpty ? exercise.tag : 'تمرین ناشناخته');
          supersetExercises.add(
            SupersetItemLog(
              exerciseId: item.exerciseId,
              exerciseName: exerciseName,
              sets: sets,
            ),
          );
        }
        exercises.add(
          SupersetExerciseLog(
            id: const Uuid().v4(),
            tag: exercise.tag,
            style: exercise.style.toString().split('.').last,
            exercises: supersetExercises,
            note: exercise.note,
          ),
        );
      }
    }

    return exercises;
  }

  /// فقط ست‌های ثبت‌شده — برای هیت‌مپ علمی جلسه.
  List<WorkoutExerciseLog> _buildSavedExerciseLogsForHeatmap() {
    final exercises = <WorkoutExerciseLog>[];

    for (final exercise in _selectedSession!.exercises) {
      if (exercise is NormalExercise) {
        final exerciseId = exercise.exerciseId.toString();
        final sets = _buildSavedSetLogs(exerciseId);
        if (sets.isEmpty) continue;
        final details = _exerciseDetails[exercise.exerciseId];
        exercises.add(
          NormalExerciseLog(
            id: const Uuid().v4(),
            exerciseId: exercise.exerciseId,
            exerciseName: details?.name ??
                (exercise.tag.isNotEmpty ? exercise.tag : 'تمرین'),
            tag: exercise.tag,
            style: exercise.style.toString().split('.').last,
            sets: sets,
            note: exercise.note,
          ),
        );
      } else if (exercise is SupersetExercise) {
        final items = <SupersetItemLog>[];
        for (final item in exercise.exercises) {
          final itemId = '${exercise.id}_${item.exerciseId}';
          final sets = _buildSavedSetLogs(itemId);
          if (sets.isEmpty) continue;
          final details = _exerciseDetails[item.exerciseId];
          items.add(
            SupersetItemLog(
              exerciseId: item.exerciseId,
              exerciseName: details?.name ??
                  (exercise.tag.isNotEmpty ? exercise.tag : 'تمرین'),
              sets: sets,
            ),
          );
        }
        if (items.isEmpty) continue;
        exercises.add(
          SupersetExerciseLog(
            id: const Uuid().v4(),
            tag: exercise.tag,
            style: exercise.style.toString().split('.').last,
            exercises: items,
            note: exercise.note,
          ),
        );
      }
    }

    return exercises;
  }

  bool _sessionLogHasSavedSets(WorkoutSessionLog sessionLog) {
    for (final exercise in sessionLog.exercises) {
      if (exercise is NormalExerciseLog) {
        if (exercise.sets.any(MuscleHeatmapAggregate.setHasWork)) {
          return true;
        }
      } else if (exercise is SupersetExerciseLog) {
        for (final item in exercise.exercises) {
          if (item.sets.any(MuscleHeatmapAggregate.setHasWork)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// فقط ست‌هایی که کاربر ثبت کرده — برای ذخیرهٔ DB هم از همین منطق استفاده شود
  /// تا با پاک‌کردن فیلدها، ست از لاگ حذف شود.
  List<ExerciseSetLog> _buildSetLogs(String exerciseId) {
    return _buildSavedSetLogs(exerciseId);
  }

  /// فقط ست‌هایی که کاربر ثبت کرده (چک سبز) — مبنای هیت‌مپ علمی.
  List<ExerciseSetLog> _buildSavedSetLogs(String exerciseId) {
    final controllers = _exerciseControllers[exerciseId];
    final saved = _setSavedStatus[exerciseId];
    if (controllers == null || saved == null) return [];

    final sets = <ExerciseSetLog>[];
    for (var i = 0; i < controllers.length; i++) {
      if (i >= saved.length || !saved[i]) continue;
      final setControllers = controllers[i];
      final repsText = setControllers['reps']?.text.trim() ?? '';
      final timeText = setControllers['time']?.text.trim() ?? '';
      final weightText = setControllers['weight']?.text.trim() ?? '';
      final rpeText = setControllers['rpe']?.text.trim() ?? '';

      final log = ExerciseSetLog(
        reps: repsText.isNotEmpty ? int.tryParse(repsText) : null,
        seconds: timeText.isNotEmpty ? int.tryParse(timeText) : null,
        weight: weightText.isNotEmpty ? double.tryParse(weightText) : null,
        rpe: rpeText.isNotEmpty ? int.tryParse(rpeText) : null,
        setType: setTypeFor(exerciseId, i),
      );
      if (!MuscleHeatmapAggregate.setHasWork(log)) continue;
      sets.add(log);
    }
    return sets;
  }

  String _findSupersetItemId(String supersetId, int exerciseId) {
    if (_selectedSession != null) {
      for (final exercise in _selectedSession!.exercises) {
        if (exercise is SupersetExercise && exercise.id == supersetId) {
          for (final item in exercise.exercises) {
            if (item.exerciseId == exerciseId) {
              return '${exercise.id}_$exerciseId';
            }
          }
        }
      }
      for (final exercise in _selectedSession!.exercises) {
        if (exercise is SupersetExercise) {
          for (final item in exercise.exercises) {
            if (item.exerciseId == exerciseId) {
              return '${exercise.id}_$exerciseId';
            }
          }
        }
      }
    }
    return '${supersetId}_$exerciseId';
  }

  void _cancelPendingAutoSaves() {
    for (final timer in _autoSaveTimers.values) {
      timer.cancel();
    }
    _autoSaveTimers.clear();
    for (final timer in _heatmapPreviewTimers.values) {
      timer.cancel();
    }
    _heatmapPreviewTimers.clear();
    _dbSaveGeneration++;
  }

  bool _isDbSaveStillValid(int generation, String sessionDay) {
    return !_isDisposed &&
        generation == _dbSaveGeneration &&
        _selectedSession?.day == sessionDay;
  }

  /// لاگ سشن فعال از روی فرم — فقط همان روز/سشن انتخاب‌شده.
  WorkoutSessionLog _buildCurrentSessionLog({String? existingId}) {
    return WorkoutSessionLog(
      id: existingId ?? const Uuid().v4(),
      day: _selectedSession!.day,
      exercises: _buildExerciseLogs(),
      notes: _selectedSession?.notes,
      programId: _selectedProgram?.id,
      sessionAnalysis: _dayAnalysisJson,
      durationSeconds: _sessionDurationSeconds,
    );
  }

  /// پاک‌سازی سشن و فرم — قبل از بارگذاری روز جدید.
  void _clearSessionFormState() {
    _cancelPendingAutoSaves();
    disposeControllers();
    bumpSessionHeatmapPreview();
    _selectedSession = null;
    _dayAnalysis = null;
    _sessionDurationSeconds = null;
    _setTypes.clear();
    _exerciseNotes.clear();
    _previousSetsByExerciseId.clear();
    _previousLogDateByExerciseId.clear();
    _clearLoggedSessionMeta();
    _hasTodayLog = false;
    _collapsedExercises.clear();
    _isLoadingData = false;
  }

  Future<void> _loadPreviousExercisePerformance() async {
    final session = _selectedSession;
    final user = GymBackend.instance.client.auth.currentUser;
    if (session == null || user == null) {
      _previousSetsByExerciseId.clear();
      _previousLogDateByExerciseId.clear();
      return;
    }

    final ids = <int>{};
    for (final exercise in session.exercises) {
      if (exercise is NormalExercise) {
        ids.add(exercise.exerciseId);
      } else if (exercise is SupersetExercise) {
        for (final item in exercise.exercises) {
          ids.add(item.exerciseId);
        }
      }
    }

    if (ids.isEmpty) {
      _previousSetsByExerciseId.clear();
      _previousLogDateByExerciseId.clear();
      return;
    }

    try {
      final logs = await _workoutLogService.getRecentLogsBeforeDate(
        user.id,
        _selectedDateOnly,
      );
      if (_isDisposed) return;
      final mapped = PreviousExercisePerformance.fromLogsWithMeta(
        logs: logs,
        exerciseIds: ids,
      );
      _previousSetsByExerciseId
        ..clear()
        ..addAll({
          for (final e in mapped.entries) e.key: e.value.sets,
        });
      _previousLogDateByExerciseId
        ..clear()
        ..addAll({
          for (final e in mapped.entries)
            if (e.value.logDate != null) e.key: e.value.logDate!,
        });
    } catch (e) {
      debugPrint('Error loading previous exercise performance: $e');
      if (!_isDisposed) {
        _previousSetsByExerciseId.clear();
        _previousLogDateByExerciseId.clear();
      }
    }
  }

  /// تغییر تاریخ تقویم: فرم خالی + بارگذاری لاگ همان روز (در صورت وجود).
  /// اگر خارج از بازهٔ برنامه باشد، هیچ کاری نمی‌کند و `false` برمی‌گرداند.
  Future<bool> changeSelectedDate(Jalali date) async {
    if (!isLogDateAllowed(date)) return false;

    final sameDay =
        date.year == _selectedDate.year &&
        date.month == _selectedDate.month &&
        date.day == _selectedDate.day;
    if (sameDay) return true;

    _awaitingSessionPickAfterDateChange = true;
    await checkLogForDate(
      date,
      showFullScreenLoader: false,
      preferRemote: true,
    );
    if (_selectedSession != null && _hasLoggedSessionOnSelectedDate) {
      _awaitingSessionPickAfterDateChange = false;
    }
    return true;
  }

  Future<void> checkLogForDate(
    Jalali date, {
    bool showFullScreenLoader = true,
    bool preferRemote = false,
  }) async {
    final generation = ++_dayLoadGeneration;
    _selectedDate = date;
    _clearSessionFormState();
    if (showFullScreenLoader) {
      _isLoadingTodayLog = true;
    } else {
      _isLoadingDayLog = true;
    }
    _safeNotifyListeners();

    final user = GymBackend.instance.client.auth.currentUser;
    if (user == null) {
      _finishDayLoad(generation, showFullScreenLoader);
      return;
    }

    if (_selectedProgram == null) {
      await loadActiveProgram();
      if (!_isDayLoadCurrent(generation)) return;
    }

    final dateTime = DateTime(
      date.toGregorian().year,
      date.toGregorian().month,
      date.toGregorian().day,
    );

    try {
      final dailyLog = await _workoutLogService.getDailyLogByDate(
        user.id,
        dateTime,
        preferRemote: preferRemote,
      );
      if (!_isDayLoadCurrent(generation)) return;

      if (dailyLog != null && _logMatchesDate(dailyLog, dateTime)) {
        _hasTodayLog = true;

        if (dailyLog.sessions.isNotEmpty) {
          final sessionLog = _pickSessionLogForDayLoad(dailyLog);
          _bindLoggedSession(sessionLog.day, dailyLog.logDate);

          WorkoutSession? foundSession;
          if (_selectedProgram != null) {
            for (final session in _selectedProgram!.sessions) {
              if (session.day == sessionLog.day) {
                foundSession = session;
                break;
              }
            }
          }

          if (foundSession != null && _selectedProgram != null) {
            _selectedSession = foundSession;
            initExerciseControllers();
            await loadExerciseDetails();
            if (!_isDayLoadCurrent(generation)) return;
            await loadSavedData(sessionLog);
          } else {
            _selectedSession = _reconstructSessionFromLog(sessionLog);
            initExerciseControllers();
            await loadExerciseDetails();
            if (!_isDayLoadCurrent(generation)) return;
            await loadSavedData(sessionLog);
          }
          if (!_isDayLoadCurrent(generation)) return;
          await _loadPreviousExercisePerformance();
          if (!_isDayLoadCurrent(generation)) return;
        } else {
          _selectedSession = null;
        }
      } else {
        _hasTodayLog = false;
        _clearLoggedSessionMeta();
        _selectedSession = null;
      }
    } catch (e) {
      debugPrint('Error loading today log: $e');
      if (!_isDayLoadCurrent(generation)) return;
      _hasTodayLog = false;
      _clearLoggedSessionMeta();
      _selectedSession = null;
    } finally {
      _finishDayLoad(generation, showFullScreenLoader);
    }
  }

  bool _isDayLoadCurrent(int generation) =>
      !_isDisposed && generation == _dayLoadGeneration;

  void _finishDayLoad(int generation, bool showFullScreenLoader) {
    if (!_isDayLoadCurrent(generation)) return;
    if (showFullScreenLoader) {
      _isLoadingTodayLog = false;
    } else {
      _isLoadingDayLog = false;
    }
    bumpSessionHeatmapPreview();
    _safeNotifyListeners();
  }

  /// اگر چند سشن در یک روز ثبت شده، آخرین سشن را بارگذاری می‌کند.
  WorkoutSessionLog _pickSessionLogForDayLoad(WorkoutDailyLog dailyLog) {
    if (dailyLog.sessions.length == 1) {
      return dailyLog.sessions.first;
    }
    return dailyLog.sessions.last;
  }

  /// ست‌هایی که مقدار دارند ولی هنوز تیک نخورده‌اند (برای هشدار تغییر تاریخ).
  bool hasUncommittedSetEdits() {
    if (_selectedSession == null) return false;
    for (final entry in _exerciseControllers.entries) {
      final saved = _setSavedStatus[entry.key];
      final controllers = entry.value;
      for (var i = 0; i < controllers.length; i++) {
        final isSaved = saved != null && i < saved.length && saved[i];
        if (isSaved) continue;
        final c = controllers[i];
        final weight = c['weight']?.text.trim() ?? '';
        final reps = c['reps']?.text.trim() ?? '';
        final time = c['time']?.text.trim() ?? '';
        if (weight.isNotEmpty || reps.isNotEmpty || time.isNotEmpty) {
          return true;
        }
      }
    }
    return false;
  }

  /// آیا برای تعویض سشن در **همین روز** باید از کاربر تأیید گرفت؟
  /// (تغییر تاریخ تقویم = انتخاب اول سشن، بدون آلارم حذف)
  SessionChangePrompt evaluateSessionChange(WorkoutSession newSession) {
    // بعد از عوض کردن تاریخ تقویم، اولین انتخاب سشن بدون آلارم.
    if (_awaitingSessionPickAfterDateChange) {
      return const SessionChangePrompt.none();
    }

    final hasUnsaved = hasUnsavedData();
    final currentSessionDay = _selectedSession?.day;

    // فقط تداخل سشن‌های همان روز تقویم (نه نام سشن در روز دیگر).
    final conflictWithSavedLog =
        _hasTodayLog &&
        _hasLoggedSessionOnSelectedDate &&
        _loggedSessionDay != null &&
        _loggedSessionDay != newSession.day;

    final conflictWithDraft =
        hasUnsaved &&
        currentSessionDay != null &&
        currentSessionDay != newSession.day;

    if (!conflictWithSavedLog && !conflictWithDraft) {
      return const SessionChangePrompt.none();
    }

    // سشن فعلی (پیش‌نویس یا ثبت‌شده) که باید حذف/پاک شود.
    final sessionToReplace = currentSessionDay ?? _loggedSessionDay;

    final dialogLoggedDay = sessionToReplace ?? '';

    final dayToDelete = conflictWithSavedLog
        ? _loggedSessionDay
        : (conflictWithDraft ? currentSessionDay : null);

    return SessionChangePrompt.needConfirm(
      sessionDayToDelete: dayToDelete,
      hasUnsavedData: hasUnsaved,
      loggedSessionDayForDialog: dialogLoggedDay,
    );
  }

  WorkoutSession _reconstructSessionFromLog(WorkoutSessionLog sessionLog) {
    final exercises = <WorkoutExercise>[];

    for (final exerciseLog in sessionLog.exercises) {
      if (exerciseLog is NormalExerciseLog) {
        final sets = exerciseLog.sets.map((setLog) {
          return ExerciseSet(
            reps: setLog.reps,
            timeSeconds: setLog.seconds,
            weight: setLog.weight,
          );
        }).toList();

        exercises.add(
          NormalExercise(
            exerciseId: exerciseLog.exerciseId,
            tag: exerciseLog.tag,
            style: ExerciseStyle.values.firstWhere(
              (e) => e.toString().split('.').last == exerciseLog.style,
              orElse: () => ExerciseStyle.setsReps,
            ),
            sets: sets,
            note: exerciseLog.note,
          ),
        );
      } else if (exerciseLog is SupersetExerciseLog) {
        final supersetItems = exerciseLog.exercises.map((itemLog) {
          final sets = itemLog.sets.map((setLog) {
            return ExerciseSet(
              reps: setLog.reps,
              timeSeconds: setLog.seconds,
              weight: setLog.weight,
            );
          }).toList();

          return SupersetItem(
            exerciseId: itemLog.exerciseId,
            style: ExerciseStyle.values.firstWhere(
              (e) => e.toString().split('.').last == exerciseLog.style,
              orElse: () => ExerciseStyle.setsReps,
            ),
            sets: sets,
          );
        }).toList();

        exercises.add(
          SupersetExercise(
            id: exerciseLog.id,
            tag: exerciseLog.tag,
            style: ExerciseStyle.values.firstWhere(
              (e) => e.toString().split('.').last == exerciseLog.style,
              orElse: () => ExerciseStyle.setsReps,
            ),
            exercises: supersetItems,
            note: exerciseLog.note,
          ),
        );
      }
    }

    return WorkoutSession(
      id: sessionLog.id,
      day: sessionLog.day,
      exercises: exercises,
      notes: sessionLog.notes,
    );
  }

  Future<void> loadSavedData(WorkoutSessionLog sessionLog) async {
    _isLoadingData = true;
    _sessionDurationSeconds = sessionLog.durationSeconds;

    for (final exerciseLog in sessionLog.exercises) {
      if (exerciseLog is NormalExerciseLog) {
        await _loadNormalExerciseData(exerciseLog);
      } else if (exerciseLog is SupersetExerciseLog) {
        await _loadSupersetExerciseData(exerciseLog);
      }
    }

    await _restoreDayAnalysis(sessionLog);

    _isLoadingData = false;
    _applyFocusAccordion();
    _refreshAllExerciseCoachFeedback();
    bumpSessionHeatmapPreview();
  }

  Future<void> _loadNormalExerciseData(NormalExerciseLog exerciseLog) async {
    final exerciseId = exerciseLog.exerciseId.toString();
    final controllers = _exerciseControllers[exerciseId];
    if (controllers == null) return;

    if (exerciseLog.note != null && exerciseLog.note!.trim().isNotEmpty) {
      _exerciseNotes[exerciseId] = exerciseLog.note!.trim();
    }
    _clearControllers(controllers);
    _populateControllers(controllers, exerciseLog.sets, exerciseId);
  }

  Future<void> _loadSupersetExerciseData(
    SupersetExerciseLog exerciseLog,
  ) async {
    for (final itemLog in exerciseLog.exercises) {
      final itemId = _findSupersetItemId(exerciseLog.id, itemLog.exerciseId);
      final controllers = _exerciseControllers[itemId];
      if (controllers == null) continue;

      _clearControllers(controllers);
      _populateControllers(controllers, itemLog.sets, itemId);
    }
  }

  void _clearControllers(List<Map<String, TextEditingController>> controllers) {
    for (final setControllers in controllers) {
      setControllers['weight']?.clear();
      setControllers['reps']?.clear();
      setControllers['time']?.clear();
      setControllers['rpe']?.clear();
    }
  }

  void _populateControllers(
    List<Map<String, TextEditingController>> controllers,
    List<ExerciseSetLog> sets,
    String exerciseId,
  ) {
    for (int i = 0; i < sets.length && i < controllers.length; i++) {
      final set = sets[i];
      final setControllers = controllers[i];

      if (set.weight != null && set.weight! > 0) {
        final w = set.weight!;
        setControllers['weight']?.text =
            w == w.roundToDouble() ? w.toInt().toString() : w.toString();
      }
      if (set.reps != null && set.reps! > 0) {
        setControllers['reps']?.text = set.reps.toString();
      }
      if (set.seconds != null && set.seconds! > 0) {
        setControllers['time']?.text = set.seconds.toString();
      }
      if (set.rpe != null && set.rpe! > 0) {
        setControllers['rpe']?.text = set.rpe.toString();
      }
      if (set.setType != null && set.setType!.trim().isNotEmpty) {
        final types = _setTypes.putIfAbsent(
          exerciseId,
          () => List<String>.filled(controllers.length, 'normal', growable: true),
        );
        while (types.length < controllers.length) {
          types.add('normal');
        }
        types[i] = set.setType!.trim();
      }

      final hasData =
          (set.weight != null && set.weight! > 0) ||
          (set.reps != null && set.reps! > 0) ||
          (set.seconds != null && set.seconds! > 0) ||
          (set.rpe != null && set.rpe! > 0);
      if (hasData && _setSavedStatus[exerciseId] != null) {
        if (_setSavedStatus[exerciseId]!.length > i) {
          _setSavedStatus[exerciseId]![i] = true;
        }
      }
    }
  }

  Future<void> onSessionSelected(
    WorkoutSession? session, {
    bool startFresh = false,
  }) async {
    final loadToken = ++_sessionLoadGeneration;
    _cancelPendingAutoSaves();

    if (session == null) {
      _selectedSession = null;
      _previousSetsByExerciseId.clear();
      _previousLogDateByExerciseId.clear();
      disposeControllers();
      bumpSessionHeatmapPreview();
      _safeNotifyListeners();
      return;
    }

    _awaitingSessionPickAfterDateChange = false;
    _isLoadingData = true;
    _dayAnalysis = null;
    _selectedSession = session;
    initExerciseControllers();
    await loadExerciseDetails();
    if (_isDisposed || loadToken != _sessionLoadGeneration) return;
    if (startFresh) {
      _clearLoggedSessionMeta();
      _hasTodayLog = false;
    } else {
      await loadSavedDataForSession(session);
      if (_isDisposed || loadToken != _sessionLoadGeneration) return;
    }
    await _loadPreviousExercisePerformance();
    if (_isDisposed || loadToken != _sessionLoadGeneration) return;
    _isLoadingData = false;
    bumpSessionHeatmapPreview();
    _safeNotifyListeners();

    final programId = _selectedProgram?.id;
    if (programId != null &&
        programId.isNotEmpty &&
        !programId.startsWith('free_workout_')) {
      unawaited(
        ActiveWorkoutSessionService().saveSelection(
          programId: programId,
          sessionDay: session.day,
        ),
      );
    }
  }

  Future<void> loadSavedDataForSession(WorkoutSession session) async {
    try {
      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null) return;

      final selectedDateTime = _selectedDateOnly;

      final dailyLog = await _workoutLogService.getDailyLogByDate(
        user.id,
        selectedDateTime,
        preferRemote: true,
      );

      if (dailyLog != null &&
          _logMatchesDate(dailyLog, selectedDateTime) &&
          dailyLog.sessions.isNotEmpty) {
        WorkoutSessionLog? matchingSessionLog;
        for (final sessionLog in dailyLog.sessions) {
          if (sessionLog.day == session.day) {
            matchingSessionLog = sessionLog;
            break;
          }
        }

        if (matchingSessionLog != null &&
            _sessionLogHasSavedSets(matchingSessionLog)) {
          _bindLoggedSession(matchingSessionLog.day, dailyLog.logDate);
          await loadSavedData(matchingSessionLog);
        } else {
          _clearLoggedSessionMeta();
          _hasTodayLog = dailyLog.sessions.any(_sessionLogHasSavedSets);
        }
      } else {
        _clearLoggedSessionMeta();
        _hasTodayLog = false;
      }
    } catch (e) {
      debugPrint('Error loading saved data for session: $e');
    }
  }

  Future<void> deleteSessionLog(String sessionDay) async {
    try {
      _cancelPendingAutoSaves();

      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null) return;

      final selectedDateTime = _selectedDateOnly;

      await _workoutLogService.deleteLogLocal(user.id, selectedDateTime);

      final dailyLog = await _workoutLogService.getDailyLogByDate(
        user.id,
        selectedDateTime,
        preferRemote: true,
      );

      if (dailyLog != null &&
          _logMatchesDate(dailyLog, selectedDateTime) &&
          dailyLog.sessions.isNotEmpty) {
        final updatedSessions = dailyLog.sessions
            .where((s) => s.day != sessionDay)
            .toList();

        if (_loggedSessionDay == sessionDay &&
            _loggedSessionDateKey == _selectedDateKey) {
          _clearLoggedSessionMeta();
        }

        if (updatedSessions.isEmpty) {
          await _workoutLogService.deleteDailyLog(dailyLog.id);
          _hasTodayLog = false;
          _clearLoggedSessionMeta();
        } else {
          final updatedDailyLog = WorkoutDailyLog(
            id: dailyLog.id,
            userId: dailyLog.userId,
            logDate: dailyLog.logDate,
            sessions: updatedSessions,
            createdAt: dailyLog.createdAt,
            updatedAt: DateTime.now(),
          );
          await _workoutLogService.updateDailyLog(updatedDailyLog);
          _hasTodayLog = updatedSessions.any(_sessionLogHasSavedSets);
        }
      } else {
        _hasTodayLog = false;
        _clearLoggedSessionMeta();
      }

      disposeControllers();
      bumpSessionHeatmapPreview();
      _safeNotifyListeners();
    } catch (e) {
      debugPrint('Error deleting session log: $e');
    }
  }

  /// چک می‌کند که آیا داده‌هایی در فرم وارد شده یا نه
  bool hasUnsavedData() {
    if (_selectedSession == null) return false;

    // بررسی تمام controllers برای پیدا کردن داده‌های وارد شده
    for (final entry in _exerciseControllers.entries) {
      final controllers = entry.value;

      for (final setControllers in controllers) {
        final weight = setControllers['weight']?.text.trim() ?? '';
        final reps = setControllers['reps']?.text.trim() ?? '';
        final time = setControllers['time']?.text.trim() ?? '';

        // اگر حداقل یکی از فیلدها مقدار داشته باشد
        if (weight.isNotEmpty || reps.isNotEmpty || time.isNotEmpty) {
          return true;
        }
      }
    }

    return false;
  }

  /// فقط فوکوس فعال را آزاد می‌کند (بدون loop روی همهٔ فیلدها).
  void unfocusAllFields() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary.hasFocus) {
      primary.unfocus();
    }
  }

  Future<void> clearCache() async {
    try {
      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null) return;
      await _workoutLogService.clearAllCache(user.id);
    } catch (e) {
      debugPrint('Error clearing cache: $e');
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _dayLoadGeneration++;
    disposeControllers();
    for (final timer in _autoSaveTimers.values) {
      timer.cancel();
    }
    _autoSaveTimers.clear();
    for (final timer in _heatmapPreviewTimers.values) {
      timer.cancel();
    }
    _heatmapPreviewTimers.clear();
    sessionHeatmapTick.dispose();
    sessionProgressTick.dispose();
    for (final tick in _exerciseRevision.values) {
      tick.dispose();
    }
    _exerciseRevision.clear();
    super.dispose();
  }

  /// Safe notify listeners - checks if disposed before notifying
  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }
}

/// نتیجه بررسی تعویض سشن در همان روز تقویم.
class SessionChangePrompt {
  const SessionChangePrompt._({
    required this.requiresConfirmation,
    this.sessionDayToDelete,
    this.hasUnsavedData = false,
    this.loggedSessionDayForDialog = '',
  });

  const SessionChangePrompt.none()
    : requiresConfirmation = false,
      sessionDayToDelete = null,
      hasUnsavedData = false,
      loggedSessionDayForDialog = '';

  factory SessionChangePrompt.needConfirm({
    required String? sessionDayToDelete,
    required bool hasUnsavedData,
    required String loggedSessionDayForDialog,
  }) {
    return SessionChangePrompt._(
      requiresConfirmation: true,
      sessionDayToDelete: sessionDayToDelete,
      hasUnsavedData: hasUnsavedData,
      loggedSessionDayForDialog: loggedSessionDayForDialog,
    );
  }

  final bool requiresConfirmation;
  final String? sessionDayToDelete;
  final bool hasUnsavedData;
  final String loggedSessionDayForDialog;
}
