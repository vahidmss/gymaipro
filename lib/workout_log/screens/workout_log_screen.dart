import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/design_system/components/gym_button.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/features/session_analysis/domain/session_analysis_snapshot.dart';
import 'package:gymaipro/features/session_analysis/presentation/widgets/session_analysis_sections.dart';
import 'package:gymaipro/my_club/services/athlete_hub_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:gymaipro/workout_log/services/beginner_starter_program_service.dart';
import 'package:gymaipro/workout_log/services/workout_active_session_store.dart';
import 'package:gymaipro/workout_log/utils/workout_log_keyboard.dart';
import 'package:gymaipro/workout_log/viewmodels/workout_log_viewmodel.dart';
import 'package:gymaipro/workout_log/widgets/workout_log_widgets.dart';
import 'package:gymaipro/workout_log/widgets/workout_log_colors.dart';
import 'package:gymaipro/workout_log/widgets/workout_pro_modals.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

class WorkoutLogScreen extends StatefulWidget {
  const WorkoutLogScreen({super.key, this.initialFreeMode = false});

  /// ورود مستقیم به حالت تمرین آزاد (بدون نیاز به برنامه فعال)
  final bool initialFreeMode;

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen>
    with WidgetsBindingObserver {
  static const _kRestPrefKey = 'workout_log_rest_seconds';

  late final WorkoutLogViewModel _viewModel;
  final BeginnerStarterProgramService _starterService =
      BeginnerStarterProgramService();
  bool _isInstallingStarter = false;
  bool _hasStarterProgram = false;
  bool _needsStarterUpgrade = false;
  bool _wasLoadingDayLog = false;
  final ValueNotifier<bool> _setupExpanded = ValueNotifier<bool>(true);
  final WorkoutSetNumpadController _numpad = WorkoutSetNumpadController();
  Timer? _restCountdownTimer;
  DateTime? _restEndTime;
  AudioPlayer? _restDonePlayer;
  WorkoutActiveSessionSnapshot? _activeSession;
  Timer? _elapsedTicker;
  final ValueNotifier<int> _elapsedSeconds = ValueNotifier<int>(0);
  final ValueNotifier<bool> _timerPaused = ValueNotifier<bool>(true);
  String? _activeUserId;
  bool _restoringSession = false;
  bool _isHandlingBack = false;
  bool _allowPop = false;
  bool _checkedStarterForEmptyState = false;
  /// ۰ = تایمر خاموش؛ پیش‌فرض ۹۰ث مثل Hevy/Strong
  int _restDurationSeconds = 90;
  final ValueNotifier<int> _restDurationTick = ValueNotifier<int>(0);
  final ValueNotifier<int> _restRemaining = ValueNotifier<int>(0);
  final ValueNotifier<bool> _restRunning = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _restSessionActive = ValueNotifier<bool>(false);
  final ValueNotifier<int> _restAttentionTick = ValueNotifier<int>(0);

  /// مدت کل همین شمارش معکوس (نوار پیشرفت) — جدا از پیش‌فرض کاربر.
  int _restSessionTotal = 90;
  bool _restGateBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _elapsedTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _tickElapsedTimer();
    });
    _viewModel = WorkoutLogViewModel();
    _viewModel.addListener(_onViewModelChanged);
    _numpad.addListener(_onNumpadChanged);
    _viewModel.initialize(startFreeMode: widget.initialFreeMode);
    unawaited(_loadRestPreference());
    unawaited(_restoreActiveSessionOnly());
  }

  String _todayDateKey() => WorkoutActiveSessionStore.dateKeyOf(DateTime.now());

  bool _isViewingToday() {
    final now = DateTime.now();
    final sel = _viewModel.selectedDate.toGregorian().toDateTime();
    return sel.year == now.year && sel.month == now.month && sel.day == now.day;
  }

  void _tickElapsedTimer() {
    final snap = _activeSession;
    if (snap == null) return;
    _elapsedSeconds.value = snap.computeElapsedSeconds();
    _timerPaused.value = snap.isPaused;
  }

  Future<void> _restoreActiveSessionOnly() async {
    if (_restoringSession) return;
    _restoringSession = true;
    try {
      final userId = await _resolveCurrentUserId();
      if (!mounted || userId == null || userId.isEmpty) return;
      _activeUserId = userId;
      final todayKey = _todayDateKey();
      final existing = await WorkoutActiveSessionStore.instance.load(
        userId,
        expectedDateKey: todayKey,
      );
      if (!mounted) return;
      if (existing != null) {
        _activeSession = existing;
        _elapsedSeconds.value = existing.computeElapsedSeconds();
        _timerPaused.value = existing.isPaused;
        _restoreRestFromSnapshot(existing);
      } else {
        _activeSession = null;
        _elapsedSeconds.value = 0;
        _timerPaused.value = true;
      }
    } finally {
      _restoringSession = false;
    }
  }

  Future<String?> _resolveCurrentUserId() async {
    if (_activeUserId != null && _activeUserId!.isNotEmpty) {
      return _activeUserId;
    }
    final userId = await _viewModel.resolveActiveUserId();
    if (userId != null && userId.isNotEmpty) {
      _activeUserId = userId;
    }
    return userId;
  }

  Future<void> _startActiveSessionNow({bool hasLoggedSets = false}) async {
    if (!_isViewingToday() || _viewModel.isAnalysisMode) return;
    final userId = await _resolveCurrentUserId();
    if (!mounted || userId == null || userId.isEmpty) return;
    final title = _viewModel.selectedSession?.day ??
        _viewModel.selectedProgram?.name ??
        (_viewModel.isFreeWorkoutMode ? 'تمرین آزاد' : 'تمرین امروز');
    final snap = await WorkoutActiveSessionStore.instance.startOrResume(
      userId: userId,
      dateKey: _todayDateKey(),
      programId: _viewModel.selectedProgram?.id,
      sessionId: _viewModel.selectedSession?.id,
      sessionTitle: title,
      isFreeMode: _viewModel.isFreeWorkoutMode,
      hasLoggedSets: hasLoggedSets,
    );
    if (!mounted) return;
    _activeSession = snap;
    _elapsedSeconds.value = snap.computeElapsedSeconds();
    _timerPaused.value = snap.isPaused;
  }

  Future<void> _ensureTimerRunningOnSetSaved() async {
    if (!_isViewingToday() || _viewModel.isAnalysisMode) return;
    final userId = await _resolveCurrentUserId();
    if (!mounted || userId == null || userId.isEmpty) return;
    if (_activeSession == null) {
      await _startActiveSessionNow(hasLoggedSets: true);
      return;
    }
    WorkoutActiveSessionSnapshot? updated = _activeSession;
    if (updated!.isPaused) {
      updated = await WorkoutActiveSessionStore.instance.resumeTimer(userId);
    }
    if (updated != null && !updated.hasLoggedSets) {
      updated = await WorkoutActiveSessionStore.instance.markSetLogged(userId) ??
          updated;
    }
    if (!mounted || updated == null) return;
    _activeSession = updated;
    _elapsedSeconds.value = updated.computeElapsedSeconds();
    _timerPaused.value = updated.isPaused;
  }

  void _restoreRestFromSnapshot(WorkoutActiveSessionSnapshot snap) {
    if (!snap.restSessionActive) return;
    final remaining = snap.computeRestRemainingSeconds();
    if (remaining <= 0) {
      unawaited(_persistRestSnapshot(
        restSessionActive: false,
        restRunning: false,
        restPausedRemainingSeconds: 0,
        restEndTime: null,
      ));
      return;
    }
    _restSessionTotal = snap.restTotalSeconds.clamp(remaining, 3600);
    _restRemaining.value = remaining;
    _restSessionActive.value = true;
    if (snap.restRunning && snap.restEndTimeEpochMs != null) {
      _restEndTime = DateTime.fromMillisecondsSinceEpoch(
        snap.restEndTimeEpochMs!,
      );
      _restRunning.value = true;
      _restCountdownTimer?.cancel();
      _restCountdownTimer = Timer.periodic(const Duration(milliseconds: 500), (
        timer,
      ) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        _syncRestTimerFromClock();
      });
    } else {
      _restEndTime = null;
      _restRunning.value = false;
    }
  }

  Future<void> _persistRestSnapshot({
    required bool restSessionActive,
    required bool restRunning,
    required int restPausedRemainingSeconds,
    required DateTime? restEndTime,
  }) async {
    final userId = _activeUserId;
    if (userId == null || userId.isEmpty) return;
    await WorkoutActiveSessionStore.instance.updateRestState(
      userId: userId,
      restSessionActive: restSessionActive,
      restRunning: restRunning,
      restTotalSeconds: _restSessionTotal,
      restPausedRemainingSeconds: restPausedRemainingSeconds,
      restEndTime: restEndTime,
    );
  }

  Future<void> _toggleWorkoutTimerPause() async {
    final userId = await _resolveCurrentUserId();
    if (userId == null || userId.isEmpty) return;
    if (_activeSession == null) {
      await _startActiveSessionNow(hasLoggedSets: _viewModel.hasAnySavedSet);
      HapticFeedback.selectionClick();
      return;
    }
    final next = _activeSession!.isPaused
        ? await WorkoutActiveSessionStore.instance.resumeTimer(userId)
        : await WorkoutActiveSessionStore.instance.pauseTimer(userId);
    if (!mounted || next == null) return;
    _activeSession = next;
    _elapsedSeconds.value = next.computeElapsedSeconds();
    _timerPaused.value = next.isPaused;
    HapticFeedback.selectionClick();
  }

  Future<void> _confirmResetWorkoutTimer() async {
    if (_activeSession == null && _elapsedSeconds.value == 0) return;
    final reset = await WidgetSafetyUtils.safeShowDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: WorkoutLogColors.sectionBackground(context),
        title: Text(
          'ریست تایمر تمرین',
          style: WorkoutLogTypography.dialogTitle(context),
        ),
        content: Text(
          'تایمر کل تمرین صفر شود؟ ست‌های ثبت‌شده پاک نمی‌شوند.',
          style: WorkoutLogTypography.dialogBody(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'صفر کن',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                color: WorkoutLogColors.warningText(context),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (reset != true || !mounted) return;
    final userId = await _resolveCurrentUserId();
    if (userId != null && userId.isNotEmpty) {
      await WorkoutActiveSessionStore.instance.clear(userId);
    }
    if (!mounted) return;
    _activeSession = null;
    _elapsedSeconds.value = 0;
    _timerPaused.value = true;
    HapticFeedback.selectionClick();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncRestTimerFromClock();
      _tickElapsedTimer();
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      unawaited(_viewModel.flushPendingSaves());
      unawaited(_persistRestSnapshot(
        restSessionActive: _restSessionActive.value,
        restRunning: _restRunning.value,
        restPausedRemainingSeconds: _restRemaining.value,
        restEndTime: _restEndTime,
      ));
    }
  }

  Future<void> _loadRestPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final v = prefs.getInt(_kRestPrefKey);
      if (v == null) return;
      _restDurationSeconds = v.clamp(0, 3600);
      _restDurationTick.value++;
    } catch (_) {}
  }

  Future<void> _persistRestPreference(int seconds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kRestPrefKey, seconds);
    } catch (_) {}
  }

  void _onNumpadChanged() {
    _viewModel.setSuppressAutoSave(_numpad.isOpen);
  }

  Future<void> _checkStarterProgram() async {
    final has = await _starterService.hasStarterProgram();
    final needsUpgrade = await _starterService.needsStarterUpgrade();
    if (!mounted) return;
    setState(() {
      _hasStarterProgram = has;
      _needsStarterUpgrade = needsUpgrade;
    });
    if (needsUpgrade) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'برنامهٔ شروع باشگاه به‌روز شده — یک‌بار «به‌روزرسانی برنامه» را بزنید.',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          duration: const Duration(seconds: 5),
          backgroundColor: AppTheme.goldColor.withValues(alpha: 0.95),
        ),
      );
    }
  }

  Future<void> _onStarterProgramTap() async {
    if (_isInstallingStarter) return;
    setState(() => _isInstallingStarter = true);
    try {
      final result = await _starterService.installAndActivate();
      await _viewModel.loadActiveProgram();
      await _viewModel.refreshAnalysisEligibility();
      await _viewModel.checkLogForDate(_viewModel.selectedDate);
      if (mounted) {
        setState(() {
          _hasStarterProgram = true;
          _needsStarterUpgrade = false;
          _isInstallingStarter = false;
        });
        await _showAiTrainerEnrollmentDialog(result);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isInstallingStarter = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceFirst('Exception: ', ''),
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  Future<void> _showAiTrainerEnrollmentDialog(
    StarterProgramActivationResult result,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await WidgetSafetyUtils.safeShowDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: isDark ? AppTheme.darkCardColor : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Row(
            children: [
              Icon(LucideIcons.bot, color: AppTheme.goldColor, size: 22.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'تحت نظارت ${AppConfig.gymAiDisplayName}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? AppTheme.darkTextColor
                        : AppTheme.lightTextColor,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            BeginnerStarterProgramService.enrollmentDialogMessage(
              trainerName: result.trainerDisplayName,
              isNewAiStudent: result.isNewAiStudent,
              upgradedFromVersion: result.upgradedFromVersion,
              rebuiltProgram: result.rebuiltProgram,
            ),
            style: WorkoutLogTypography.dialogBody(
              context,
            ).copyWith(fontSize: 13.5.sp),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'باشه، شروع می‌کنم',
                style: WorkoutLogTypography.chip(
                  context,
                  selected: true,
                ).copyWith(fontSize: 14.sp),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _onViewModelChanged() {
    if (!mounted) return;
    final loading = _viewModel.isLoadingDayLog;
    final finishedLoad = _wasLoadingDayLog && !loading;
    _wasLoadingDayLog = loading;
    if (finishedLoad && _viewModel.hasAnySavedSet) {
      _setupExpanded.value = false;
    }
    if (!_viewModel.isLoadingTodayLog &&
        _viewModel.selectedProgram == null &&
        !_checkedStarterForEmptyState) {
      _checkedStarterForEmptyState = true;
      unawaited(_checkStarterProgram());
    }
    if (!loading &&
        _isViewingToday() &&
        !_viewModel.isAnalysisMode &&
        _activeSession != null &&
        _viewModel.selectedSession != null) {
      final nextTitle = _viewModel.selectedSession!.day;
      if (nextTitle.trim().isNotEmpty &&
          nextTitle != _activeSession!.sessionTitle) {
        _activeSession = _activeSession!.copyWith(
          sessionTitle: nextTitle,
          sessionId: _viewModel.selectedSession!.id,
          programId: _viewModel.selectedProgram?.id,
        );
        unawaited(WorkoutActiveSessionStore.instance.save(_activeSession!));
      }
    }
    WidgetSafetyUtils.safeSetState(this, () {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _elapsedTicker?.cancel();
    _elapsedSeconds.dispose();
    _timerPaused.dispose();
    unawaited(_persistRestSnapshot(
      restSessionActive: _restSessionActive.value,
      restRunning: _restRunning.value,
      restPausedRemainingSeconds: _restRemaining.value,
      restEndTime: _restEndTime,
    ));
    _restCountdownTimer?.cancel();
    _restRemaining.dispose();
    _restRunning.dispose();
    _restSessionActive.dispose();
    _restAttentionTick.dispose();
    _setupExpanded.dispose();
    _restDurationTick.dispose();
    _numpad.removeListener(_onNumpadChanged);
    _numpad.dispose();
    unawaited(_restDonePlayer?.dispose() ?? Future<void>.value());
    _viewModel.removeListener(_onViewModelChanged);
    _viewModel.dispose();
    super.dispose();
  }

  void _syncRestTimerFromClock() {
    if (!_restRunning.value || _restEndTime == null) return;
    final msLeft = _restEndTime!.difference(DateTime.now()).inMilliseconds;
    if (msLeft <= 0) {
      _restCountdownTimer?.cancel();
      _restEndTime = null;
      _restRemaining.value = 0;
      _restRunning.value = false;
      _restSessionActive.value = false;
      unawaited(_persistRestSnapshot(
        restSessionActive: false,
        restRunning: false,
        restPausedRemainingSeconds: 0,
        restEndTime: null,
      ));
      unawaited(_notifyRestCompleted());
      return;
    }
    _restRemaining.value = (msLeft / 1000).ceil();
  }

  void _startRestTimer() {
    if (_restRunning.value) return;
    if (_restRemaining.value <= 0) return;

    _restEndTime = DateTime.now().add(Duration(seconds: _restRemaining.value));
    _restRunning.value = true;
    unawaited(_persistRestSnapshot(
      restSessionActive: true,
      restRunning: true,
      restPausedRemainingSeconds: _restRemaining.value,
      restEndTime: _restEndTime,
    ));
    _restCountdownTimer?.cancel();
    _restCountdownTimer = Timer.periodic(const Duration(milliseconds: 500), (
      timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _syncRestTimerFromClock();
    });
  }

  void _pauseRestTimer() {
    _syncRestTimerFromClock();
    _restCountdownTimer?.cancel();
    _restEndTime = null;
    if (!_restRunning.value) return;
    _restRunning.value = false;
    unawaited(_persistRestSnapshot(
      restSessionActive: _restSessionActive.value,
      restRunning: false,
      restPausedRemainingSeconds: _restRemaining.value,
      restEndTime: null,
    ));
  }

  void _toggleRestPause() {
    if (_restRunning.value) {
      _pauseRestTimer();
    } else if (_restSessionActive.value && _restRemaining.value > 0) {
      _startRestTimer();
    }
  }

  void _skipRestTimer() {
    _restCountdownTimer?.cancel();
    _restEndTime = null;
    _restRemaining.value = 0;
    _restRunning.value = false;
    _restSessionActive.value = false;
    unawaited(_persistRestSnapshot(
      restSessionActive: false,
      restRunning: false,
      restPausedRemainingSeconds: 0,
      restEndTime: null,
    ));
  }

  void _adjustRestBy(int delta) {
    if (!_restSessionActive.value) return;
    if (_restRunning.value && _restEndTime != null) {
      _syncRestTimerFromClock();
    }
    final next = (_restRemaining.value + delta).clamp(0, 3600);
    _restRemaining.value = next;
    if (_restRunning.value) {
      _restEndTime = DateTime.now().add(Duration(seconds: next));
    }
    if (next > _restSessionTotal) {
      _restSessionTotal = next;
    }
    if (next <= 0) {
      _skipRestTimer();
      return;
    }
    if (!_restRunning.value) {
      _startRestTimer();
    } else {
      unawaited(_persistRestSnapshot(
        restSessionActive: true,
        restRunning: true,
        restPausedRemainingSeconds: next,
        restEndTime: _restEndTime,
      ));
    }
  }

  /// شروع/ریست تایمر با مدت پیش‌فرض (بعد از ثبت ست).
  void _startFreshRest([int? seconds]) {
    final s = (seconds ?? _restDurationSeconds).clamp(0, 3600);
    if (s <= 0) {
      _skipRestTimer();
      return;
    }
    _restCountdownTimer?.cancel();
    _restSessionTotal = s;
    _restRemaining.value = s;
    _restSessionActive.value = true;
    _restRunning.value = false;
    _startRestTimer();
  }

  Future<void> _openRestSettings() async {
    _dismissKeyboard();
    final picked = await showRestDurationPicker(
      context,
      currentSeconds: _restDurationSeconds,
    );
    if (!mounted || picked == null) return;
    _restDurationSeconds = picked;
    _restDurationTick.value++;
    unawaited(_persistRestPreference(picked));
    if (picked <= 0) {
      _skipRestTimer();
    }
  }

  Future<void> _notifyRestCompleted() async {
    try {
      if (!kIsWeb) {
        final prefs = await SharedPreferences.getInstance();
        final vibrationOn = prefs.getBool('vibration_enabled') ?? true;
        if (vibrationOn && await Vibration.hasVibrator()) {
          if (await Vibration.hasCustomVibrationsSupport()) {
            await Vibration.vibrate(duration: 480);
            await Future<void>.delayed(const Duration(milliseconds: 140));
            await Vibration.vibrate(duration: 320);
          } else {
            await Vibration.vibrate();
            await Future<void>.delayed(const Duration(milliseconds: 160));
            await Vibration.vibrate();
          }
        }
      }
    } catch (_) {}

    try {
      final prefs = await SharedPreferences.getInstance();
      final vibrationOn = prefs.getBool('vibration_enabled') ?? true;
      if (vibrationOn) {
        for (var i = 0; i < 4; i++) {
          await HapticFeedback.heavyImpact();
          await Future<void>.delayed(const Duration(milliseconds: 40));
        }
      }
    } catch (_) {}

    try {
      final player = _restDonePlayer ??= AudioPlayer();
      final prefs = await SharedPreferences.getInstance();
      final soundOn = prefs.getBool('sound_enabled') ?? true;
      if (soundOn) {
        await player.stop();
        await player.play(AssetSource('sounds/rest_timer_done.wav'));
      }
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'استراحت تموم شد، بزن بریم ست بعدی!',
          textDirection: TextDirection.rtl,
        ),
        backgroundColor: AppTheme.successColor,
      ),
    );
  }

  void _dismissKeyboard() {
    _numpad.close();
    WorkoutLogKeyboard.dismiss(context);
  }

  void _exitScreenSafely() {
    if (!mounted || _allowPop) return;
    _allowPop = true;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _handleBackPressed() async {
    if (_allowPop || _isHandlingBack) return;
    if (_numpad.isOpen) {
      _numpad.close();
      return;
    }
    if (!mounted) return;

    _isHandlingBack = true;
    try {
      // Snapshot & save in background so Back never hangs waiting on HTTP.
      _viewModel.persistSnapshotBeforeExit();
      unawaited(
        _persistRestSnapshot(
          restSessionActive: _restSessionActive.value,
          restRunning: _restRunning.value,
          restPausedRemainingSeconds: _restRemaining.value,
          restEndTime: _restEndTime,
        ),
      );

      if (_viewModel.hasUncommittedSetEdits()) {
        final leave = await WidgetSafetyUtils.safeShowDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: WorkoutLogColors.sectionBackground(context),
            title: Text(
              'ست‌های ثبت‌نشده دارید',
              style: WorkoutLogTypography.dialogTitle(context),
            ),
            content: Text(
              'مقادیر برخی ست‌ها وارد شده اما هنوز تیک ثبت نخورده‌اند. اگر خارج شوید این مقادیر ذخیره نمی‌شوند.',
              style: WorkoutLogTypography.dialogBody(context),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('بمان و ثبت کن'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  'خروج بدون ثبت',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    color: WorkoutLogColors.warningText(context),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        );
        if (leave != true || !mounted) return;
      }

      _exitScreenSafely();
    } finally {
      _isHandlingBack = false;
    }
  }

  Future<bool> _handleSaveSet(String exerciseId, int setIndex) async {
    final statusBefore = _viewModel.setSavedStatus[exerciseId];
    final alreadySaved = statusBefore != null &&
        statusBefore.length > setIndex &&
        statusBefore[setIndex];

    // وسط استراحت ست جدید؟ مسدود نکن — فقط واکنش بده.
    if (!alreadySaved &&
        _restSessionActive.value &&
        _restRemaining.value > 0) {
      if (_restGateBusy) return false;
      _restGateBusy = true;
      _restAttentionTick.value++;
      HapticFeedback.mediumImpact();
      try {
        final choice = await showRestStillActiveSheet(
          context,
          remainingSeconds: _restRemaining.value,
        );
        if (!mounted) return false;
        if (choice != RestStillActiveChoice.skipAndSave) return false;
        _skipRestTimer();
      } finally {
        _restGateBusy = false;
      }
    }

    final hadAny = _viewModel.hasAnySavedSet;
    final catalogId = int.tryParse(exerciseId.split('_').last) ?? 0;
    final wasAlreadyPr =
        catalogId > 0 &&
        (_viewModel.evaluateExerciseBestInSession(exerciseId, catalogId)?.isNewPr ??
            false);

    await _viewModel.saveSet(exerciseId, setIndex);
    if (!mounted) return false;
    final status = _viewModel.setSavedStatus[exerciseId];
    final isSaved =
        status != null && status.length > setIndex && status[setIndex];
    if (!isSaved) return false;

    unawaited(_ensureTimerRunningOnSetSaved());

    final afterPr = catalogId > 0
        ? _viewModel.evaluateExerciseBestInSession(exerciseId, catalogId)
        : null;
    if (!wasAlreadyPr && afterPr != null && afterPr.isNewPr) {
      unawaited(HapticFeedback.heavyImpact());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '🏆 رکورد شخصی جدید! 1RM تخمینی: ${TrainerConsoleFormat.digits(afterPr.est1Rm.round())} کیلوگرم',
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontWeight: FontWeight.w800,
            ),
          ),
          backgroundColor: AppTheme.goldColor,
          duration: const Duration(seconds: 3),
        ),
      );
    } else {
      HapticFeedback.lightImpact();
    }

    if (!hadAny && _setupExpanded.value) {
      _setupExpanded.value = false;
    }
    // مثل Hevy/Strong: بعد از ثبت ست، استراحت خودکار شروع می‌شود.
    if (_restDurationSeconds > 0) {
      _startFreshRest();
    }
    return true;
  }

  Future<void> _startFreeWorkout() async {
    _dismissKeyboard();
    await _viewModel.startFreeWorkout();
  }

  Future<void> _addExerciseToWorkout() async {
    _dismissKeyboard();
    final picked = await FreeWorkoutExercisePickerSheet.show(context);
    if (picked == null || !mounted) return;
    await _viewModel.addExerciseToSession(picked);
  }

  Future<void> _editExerciseNote(
    String exerciseId,
    String exerciseName,
    String? currentNote,
  ) async {
    _dismissKeyboard();
    final updated = await showWorkoutExerciseNoteDialog(
      context,
      exerciseName: exerciseName,
      initialNote: currentNote,
    );
    if (updated == null || !mounted) return;
    _viewModel.setExerciseNote(exerciseId, updated);
  }

  Future<void> _finishWorkoutAndCelebrate() async {
    _dismissKeyboard();
    _skipRestTimer();
    final finalElapsed = _activeSession?.computeElapsedSeconds() ??
        _elapsedSeconds.value;
    await _viewModel.recordSessionDuration(finalElapsed);
    await _viewModel.flushPendingSaves();
    final userId = _activeUserId;
    if (userId != null && userId.isNotEmpty) {
      await WorkoutActiveSessionStore.instance.clear(userId);
    }
    _activeSession = null;
    _elapsedSeconds.value = 0;
    _timerPaused.value = true;
    AthleteHubService.instance.invalidatePrCache();
    if (!mounted) return;
    final (completed, total) = _viewModel.sessionSetCounts;
    final shouldExit = await WorkoutFinishCelebrationSheet.show(
      context,
      sessionTitle:
          _viewModel.selectedSession?.day ??
          _viewModel.selectedProgram?.name ??
          'تمرین امروز',
      elapsedSeconds: finalElapsed,
      completedSets: completed,
      totalSets: total,
      completedExercises: _viewModel.completedExercisesCount,
      totalVolumeKg: _viewModel.sessionTotalVolumeKg,
      brokenPrs: _viewModel.sessionBrokenPrs,
    );
    if (shouldExit == true && mounted) {
      _exitScreenSafely();
    }
  }

  String _formatClock(int seconds) {
    final s = seconds.clamp(0, 86400);
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final rem = s % 60;
    if (h > 0) {
      return '${TrainerConsoleFormat.digits(h)}:${TrainerConsoleFormat.digits(m.toString().padLeft(2, '0'))}:${TrainerConsoleFormat.digits(rem.toString().padLeft(2, '0'))}';
    }
    return '${TrainerConsoleFormat.digits(m.toString().padLeft(2, '0'))}:${TrainerConsoleFormat.digits(rem.toString().padLeft(2, '0'))}';
  }

  Widget _buildWorkoutProBar(BuildContext context) {
    final t = context.tokens;
    final showLiveTimer = _isViewingToday();
    return ListenableBuilder(
      listenable: Listenable.merge([
        _elapsedSeconds,
        _timerPaused,
        _viewModel.sessionProgressTick,
      ]),
      builder: (context, _) {
        final prs = _viewModel.sessionBrokenPrs.length;
        final canFinish = _viewModel.hasAnySavedSet;
        final isPaused = _timerPaused.value;
        final hasStarted = _activeSession != null;

        return Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: t.surface,
            border: Border(bottom: BorderSide(color: t.borderSubtle)),
          ),
          child: Row(
            children: [
              if (showLiveTimer) ...[
                InkWell(
                  onTap: () => unawaited(_toggleWorkoutTimerPause()),
                  onLongPress: hasStarted
                      ? () => unawaited(_confirmResetWorkoutTimer())
                      : null,
                  borderRadius: GymRadius.radiusSm,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 9.w,
                      vertical: 5.h,
                    ),
                    decoration: BoxDecoration(
                      color: hasStarted && !isPaused
                          ? t.accentSoft
                          : t.neutralFill,
                      borderRadius: GymRadius.radiusSm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          !hasStarted || isPaused
                              ? LucideIcons.play
                              : LucideIcons.pause,
                          size: 14,
                          color: !hasStarted || isPaused
                              ? t.textSecondary
                              : t.inkAccent,
                        ),
                        SizedBox(width: 5.w),
                        if (!hasStarted) ...[
                          Text(
                            'شروع',
                            style: GymTypography.metaStrong.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                          SizedBox(width: 5.w),
                        ],
                        Text(
                          GymNumbers.digits(_formatClock(_elapsedSeconds.value)),
                          textDirection: TextDirection.ltr,
                          style: GymTypography.metaStrong
                              .copyWith(
                                color: !hasStarted || isPaused
                                    ? t.textSecondary
                                    : t.textPrimary,
                              )
                              .tabular,
                        ),
                      ],
                    ),
                  ),
                ),
                if (hasStarted) ...[
                  SizedBox(width: 4.w),
                  IconButton(
                    tooltip: 'صفر کردن تایمر',
                    onPressed: () => unawaited(_confirmResetWorkoutTimer()),
                    padding: EdgeInsets.all(6.w),
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    icon: Icon(
                      LucideIcons.rotateCcw,
                      size: 14,
                      color: t.textSecondary,
                    ),
                  ),
                ],
              ],
              if (prs > 0) ...[
                SizedBox(width: 8.w),
                Icon(LucideIcons.trophy, size: 14, color: t.inkAccent),
                SizedBox(width: 4.w),
                Text(
                  '${GymNumbers.integer(prs)} رکورد',
                  style: GymTypography.metaStrong
                      .copyWith(color: t.inkAccent)
                      .tabular,
                ),
              ],
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: canFinish ? _finishWorkoutAndCelebrate : null,
                style: FilledButton.styleFrom(
                  backgroundColor: canFinish ? t.accent : t.neutralFill,
                  foregroundColor: canFinish ? t.onAccent : t.textDisabled,
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                  minimumSize: const Size(0, 38),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const RoundedRectangleBorder(
                    borderRadius: GymRadius.radiusSm,
                  ),
                ),
                icon: const Icon(LucideIcons.flag, size: 14),
                label: Text(
                  'پایان تمرین',
                  style: GymTypography.metaStrong.copyWith(
                    color: canFinish ? t.onAccent : t.textDisabled,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleUnsaveSet(String exerciseId, int setIndex) async {
    await _viewModel.unsaveSet(exerciseId, setIndex);
  }

  void _navigateToExerciseTutorial(int exerciseId) {
    _dismissKeyboard();
    final exercise = _viewModel.exerciseDetails[exerciseId];
    if (exercise != null) {
      if (context.mounted) {
        Navigator.pushNamed(
          context,
          '/exercise-detail',
          arguments: {'exercise': exercise},
        );
      }
    }
  }

  void _toggleExerciseCollapse(String exerciseId) {
    _dismissKeyboard();
    _viewModel.toggleExerciseCollapse(exerciseId);
  }

  Future<void> _onSessionSelected(WorkoutSession? session) async {
    _dismissKeyboard();
    await _viewModel.flushPendingSaves();
    if (!mounted || _viewModel.isLoadingDayLog) return;

    if (session == null) {
      await _viewModel.onSessionSelected(null);
      return;
    }

    final prompt = _viewModel.evaluateSessionChange(session);
    if (prompt.requiresConfirmation) {
      final gregorian = _viewModel.selectedDate.toGregorian();
      final dateTime = gregorian.toDateTime();

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => SessionChangeDialog(
          dateTime: dateTime,
          loggedSessionDay: prompt.loggedSessionDayForDialog,
          newSessionDay: session.day,
          hasUnsavedData: prompt.hasUnsavedData,
        ),
      );

      if (confirmed != true) {
        return;
      }

      final dayToDelete = prompt.sessionDayToDelete;
      if (dayToDelete != null && dayToDelete.isNotEmpty) {
        await _viewModel.deleteSessionLog(dayToDelete);
      }

      await _viewModel.onSessionSelected(session, startFresh: true);
      return;
    }

    await _viewModel.onSessionSelected(session);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gregorian = _viewModel.selectedDate.toGregorian();
    final dateTime = gregorian.toDateTime();
    final hasSession = _viewModel.selectedSession != null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Theme(
        data: Theme.of(context).copyWith(
          scaffoldBackgroundColor: context.backgroundColor,
          appBarTheme: AppTheme.pageAppBarTheme(
            context,
            backgroundColor:
                isDark ? context.backgroundColor : Colors.transparent,
          ),
        ),
        child: PopScope(
          canPop: _allowPop,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            unawaited(_handleBackPressed());
          },
          child: Scaffold(
                // ui-health: keyboard-inset-ok — جلوگیری از resize کل لیست هنگام IME
                resizeToAvoidBottomInset: false,
                backgroundColor: context.backgroundColor,
                appBar: WorkoutLogAppBar(
                  selectedDate: dateTime,
                  onBackPressed: () => unawaited(_handleBackPressed()),
                  onLogSummaryPressed: _viewModel.selectedProgram == null
                      ? null
                      : _showLogSummary,
                  onHeatmapPressed: _viewModel.selectedProgram == null
                      ? null
                      : _showSessionHeatmap,
                ),
                body: _viewModel.isLoadingTodayLog
                    ? const WorkoutLogLoadingWidget()
                    : _viewModel.selectedProgram == null
                    ? EmptyStateWidgets.noActiveProgram(
                        context,
                        onStarterProgramTap: _onStarterProgramTap,
                        onFreeWorkoutTap: () => unawaited(_startFreeWorkout()),
                        isInstallingStarter: _isInstallingStarter,
                        hasStarterProgram: _hasStarterProgram,
                        needsStarterUpgrade: _needsStarterUpgrade,
                      )
                    : TapRegion(
                        onTapOutside: (_) => _dismissKeyboard(),
                        child: Column(
                          children: [
                      if (hasSession)
                        ListenableBuilder(
                          listenable: Listenable.merge([
                            _setupExpanded,
                            _restDurationTick,
                          ]),
                          builder: (context, _) {
                            return WorkoutSessionProgressStrip(
                              viewModel: _viewModel,
                              restDefaultSeconds: _restDurationSeconds,
                              onRestSettingsTap: _openRestSettings,
                              onSessionTap: () {
                                _setupExpanded.value = !_setupExpanded.value;
                              },
                              setupExpanded: _setupExpanded.value,
                            );
                          },
                        ),
                      if (hasSession && !_viewModel.isAnalysisMode)
                        _buildWorkoutProBar(context),
                      Expanded(
                        child: ListenableBuilder(
                          listenable: _setupExpanded,
                          builder: (context, _) {
                            return NotificationListener<ScrollUpdateNotification>(
                              onNotification: (notification) {
                                // فقط درگ دستی کاربر — نه ensureVisible برنامه‌ای
                                if (notification.dragDetails != null &&
                                    _numpad.isOpen) {
                                  _numpad.close();
                                }
                                return false;
                              },
                              child: CustomScrollView(
                                cacheExtent: 480,
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                slivers: [
                                  if (_viewModel.selectedProgram != null)
                                    SliverToBoxAdapter(
                                      child: WorkoutWeekDateStrip(
                                        selectedDate: _viewModel.selectedDate,
                                        enabled: !_viewModel.isLoadingDayLog,
                                        isDateEnabled:
                                            _viewModel.isLogDateAllowed,
                                        onDateSelected: (day) {
                                          unawaited(_applySelectedJalali(day));
                                        },
                                        onOpenCalendar: _showDatePicker,
                                      ),
                                    ),
                                  SliverToBoxAdapter(
                                    child: SizedBox(height: 4.h),
                                  ),
                                  if (!hasSession || _setupExpanded.value)
                                    SliverToBoxAdapter(
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          16.w,
                                          4.h,
                                          16.w,
                                          0,
                                        ),
                                        child: WorkoutTrainerSupervisionCard(
                                          programId:
                                              _viewModel.selectedProgram!.id,
                                          selectedProgram:
                                              _viewModel.selectedProgram,
                                          selectedSession:
                                              _viewModel.selectedSession,
                                          sessionsLocked:
                                              _viewModel.isLoadingDayLog,
                                          onSessionSelected: _onSessionSelected,
                                        ),
                                      ),
                                    ),
                                  if (_viewModel.isAnalysisMode &&
                                      _viewModel.dayAnalysis != null)
                                    ..._buildAnalysisSlivers(
                                      _viewModel.dayAnalysis!,
                                    )
                                  else ...[
                                    ..._buildExerciseSlivers(),
                                    SliverToBoxAdapter(
                                      child: ValueListenableBuilder<int>(
                                        valueListenable:
                                            _viewModel.sessionProgressTick,
                                        builder: (context, _, __) {
                                          if (!_viewModel
                                              .showFinishAndAnalyzeChrome) {
                                            return const SizedBox.shrink();
                                          }
                                          final enabled = _viewModel
                                                  .canFinishAndAnalyze &&
                                              !_viewModel.isFinishingAnalysis;
                                          return Padding(
                                            padding: EdgeInsets.fromLTRB(
                                              16.w,
                                              12.h,
                                              16.w,
                                              8.h,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: <Widget>[
                                                GymButton(
                                                  label: ProductCopy
                                                      .finishWorkoutAndAnalyze,
                                                  fullWidth: true,
                                                  loading: _viewModel
                                                      .isFinishingAnalysis,
                                                  icon: LucideIcons.lineChart,
                                                  onPressed: enabled
                                                      ? () {
                                                          HapticFeedback
                                                              .mediumImpact();
                                                          unawaited(
                                                            _finishAndAnalyze(),
                                                          );
                                                        }
                                                      : null,
                                                ),
                                                if (!_viewModel
                                                    .canFinishAndAnalyze) ...[
                                                  SizedBox(height: 8.h),
                                                  Text(
                                                    ProductCopy
                                                        .finishWorkoutAndAnalyzeHint,
                                                    textAlign: TextAlign.center,
                                                    style: GymTypography.meta
                                                        .copyWith(
                                                          color: context
                                                              .tokens
                                                              .textSecondary,
                                                        ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                  SliverToBoxAdapter(
                                    child: SizedBox(height: 88.h),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      // داک استراحت — نزدیک اکشن کاربر (بالای نام‌پد)
                      if (hasSession && !_viewModel.isAnalysisMode)
                        ListenableBuilder(
                          listenable: Listenable.merge([
                            _restRemaining,
                            _restRunning,
                            _restSessionActive,
                            _restAttentionTick,
                          ]),
                          builder: (context, _) {
                            final active = _restSessionActive.value &&
                                _restRemaining.value > 0;
                            return AnimatedSize(
                              duration: GymMotion.durationOf(
                                context,
                                GymMotion.standardDuration,
                              ),
                              curve: GymMotion.curveOf(context),
                              alignment: Alignment.bottomCenter,
                              child: active
                                  ? WorkoutRestTimerBar(
                                      remainingSeconds: _restRemaining.value,
                                      totalSeconds: _restSessionTotal,
                                      isRunning: _restRunning.value,
                                      attentionToken: _restAttentionTick.value,
                                      onTogglePause: _toggleRestPause,
                                      onMinus15: () => _adjustRestBy(-15),
                                      onPlus15: () => _adjustRestBy(15),
                                      onSkip: _skipRestTimer,
                                    )
                                  : const SizedBox(width: double.infinity),
                            );
                          },
                        ),
                      if (!_viewModel.isAnalysisMode)
                        WorkoutSetNumpadBar(controller: _numpad),
                    ],
                  ),
                ),
              ),
            ),
      ),
    );
  }

  List<Widget> _buildExerciseSlivers() {
    if (_viewModel.selectedSession == null) {
      return [
        SliverToBoxAdapter(child: EmptyStateWidgets.noSessionSelected()),
      ];
    }

    if (_viewModel.selectedSession!.exercises.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
            child: Column(
              children: [
                EmptyStateWidgets.noExercisesInSession(),
                SizedBox(height: 12.h),
                FilledButton.icon(
                  onPressed: _addExerciseToWorkout,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.goldColor,
                    foregroundColor: AppTheme.onGoldColor,
                    padding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 12.h,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('افزودن اولین حرکت'),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    final exercises = _viewModel.selectedSession!.exercises;
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final exercise = exercises[index];
              final key = _exerciseUiKey(exercise);
              return RepaintBoundary(
                child: ValueListenableBuilder<int>(
                  valueListenable: _viewModel.exerciseListenable(key),
                  builder: (context, _, __) {
                    return ExerciseCard(
                      exercise: exercise,
                      orderIndex: index + 1,
                      exerciseDetails: _viewModel.exerciseDetails,
                      exerciseControllers: _viewModel.exerciseControllers,
                      exerciseFocusNodes: _viewModel.exerciseFocusNodes,
                      setSavedStatus: _viewModel.setSavedStatus,
                      collapsedExercises: _viewModel.collapsedExercises,
                      exerciseCoachFeedback:
                          _viewModel.exerciseCoachFeedback,
                      previousSetsByExerciseId:
                          _viewModel.previousSetsByExerciseId,
                      historicalPrs: _viewModel.historicalPrs,
                      setTypesByExercise: _viewModel.setTypes,
                      exerciseNotes: _viewModel.exerciseNotes,
                      onCycleSetType: _viewModel.cycleSetType,
                      onEditNote: _editExerciseNote,
                      onAddSet: _viewModel.isFreeWorkoutMode
                          ? _viewModel.addSetToNormalExercise
                          : null,
                      onToggleCollapse: _toggleExerciseCollapse,
                      onNavigateToTutorial: _navigateToExerciseTutorial,
                      onSaveSet: _handleSaveSet,
                      onUnsaveSet: _handleUnsaveSet,
                      onDismissKeyboard: _dismissKeyboard,
                      numpad: _numpad,
                    );
                  },
                ),
              );
            },
            childCount: exercises.length,
            addRepaintBoundaries: false,
          ),
        ),
      ),
      if (_viewModel.isFreeWorkoutMode)
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 4.h),
            child: OutlinedButton.icon(
              onPressed: _addExerciseToWorkout,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.goldColor,
                side: BorderSide(
                  color: AppTheme.goldColor.withValues(alpha: 0.45),
                ),
                padding: EdgeInsets.symmetric(vertical: 11.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              icon: const Icon(LucideIcons.plusCircle, size: 17),
              label: const Text('افزودن حرکت به تمرین آزاد'),
            ),
          ),
        ),
    ];
  }

  String _exerciseUiKey(WorkoutExercise exercise) {
    if (exercise is NormalExercise) {
      return exercise.exerciseId.toString();
    }
    if (exercise is SupersetExercise) {
      return exercise.id;
    }
    return exercise.hashCode.toString();
  }

  List<Widget> _buildAnalysisSlivers(SessionAnalysisSnapshot snapshot) {
    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.fromLTRB(14.w, 8.h, 14.w, 0),
          child: SessionAnalysisBody(
            snapshot: snapshot,
            compact: true,
            onResumeEditing: () {
              HapticFeedback.selectionClick();
              _viewModel.resumeSessionEditing();
            },
            onNarrativeReady: _viewModel.rememberAnalysisNarrative,
          ),
        ),
      ),
    ];
  }

  Future<void> _finishAndAnalyze() async {
    _dismissKeyboard();
    _numpad.close();
    _skipRestTimer();
    final finalElapsed =
        _activeSession?.computeElapsedSeconds() ?? _elapsedSeconds.value;
    if (finalElapsed > 0) {
      await _viewModel.recordSessionDuration(finalElapsed);
    }
    final userId = _activeUserId;
    if (userId != null && userId.isNotEmpty) {
      await WorkoutActiveSessionStore.instance.clear(userId);
    }
    _activeSession = null;
    _elapsedSeconds.value = 0;
    _timerPaused.value = true;
    final snapshot = await _viewModel.finishAndBuildAnalysis();
    if (!mounted || snapshot == null) return;
    // Stay on the same day — analysis replaces the logging list.
    setState(() {
      _setupExpanded.value = false;
    });
  }

  Future<void> _showDatePicker() async {
    if (_viewModel.isLoadingDayLog) return;
    _dismissKeyboard();
    final gregorian = _viewModel.selectedDate.toGregorian();
    final dateTime = gregorian.toDateTime();
    final bounds = _viewModel.logDateBounds;

    final picked = await WidgetSafetyUtils.safeShowDialog<DateTime>(
      context: context,
      builder: (context) => PersianDatePickerDialog(
        selectedDate: dateTime,
        minDate: bounds?.from,
        maxDate: bounds?.to,
      ),
    );

    if (picked == null || !mounted) return;
    await _applyCalendarDate(picked);
  }

  Future<void> _applyCalendarDate(DateTime date) async {
    final pickedDay = DateTime(date.year, date.month, date.day);
    final jalali = Gregorian.fromDateTime(pickedDay).toJalali();
    await _applySelectedJalali(jalali);
  }

  Future<void> _applySelectedJalali(Jalali jalali) async {
    final current = _viewModel.selectedDate;
    if (jalali.year == current.year &&
        jalali.month == current.month &&
        jalali.day == current.day) {
      return;
    }

    if (!_viewModel.isLogDateAllowed(jalali)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'فقط از روز شروع برنامه تا امروز می‌توانی ثبت کنی',
            style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13.sp),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    if (_viewModel.hasUncommittedSetEdits()) {
      final confirmed = await WidgetSafetyUtils.safeShowDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: WorkoutLogColors.sectionBackground(context),
          title: Text(
            'تغییر تاریخ',
            style: WorkoutLogTypography.dialogTitle(context),
          ),
          content: Text(
            'ست‌هایی را نوشته‌ای که هنوز ثبت نشده‌اند. با عوض کردن تاریخ پاک می‌شوند.',
            style: WorkoutLogTypography.dialogBody(context),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('بمان'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'ادامه',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  color: WorkoutLogColors.warningText(context),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    _dismissKeyboard();
    await _viewModel.flushPendingSaves();
    if (!mounted) return;
    final ok = await _viewModel.changeSelectedDate(jalali);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'فقط از روز شروع برنامه تا امروز می‌توانی ثبت کنی',
            style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13.sp),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _showLogSummary() async {
    _dismissKeyboard();
    final gregorian = _viewModel.selectedDate.toGregorian();
    final dateTime = gregorian.toDateTime();
    await WorkoutLogSummarySheet.show(
      context,
      viewModel: _viewModel,
      dateTime: dateTime,
    );
  }

  Future<void> _showSessionHeatmap() async {
    _dismissKeyboard();
    if (_viewModel.selectedSession == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'اول یک جلسه انتخاب کن',
            style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13.sp),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    await SessionMuscleHeatmapSheet.show(context, viewModel: _viewModel);
  }
}
