import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/components/gym_progress_ring.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/live_workout/application/live_workout_session_store.dart';
import 'package:gymaipro/features/product_experience/active_workout_session_service.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:gymaipro/workout_log/models/workout_program_log.dart';
import 'package:gymaipro/workout_log/services/workout_active_session_store.dart';
import 'package:gymaipro/workout_log/services/workout_program_log_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// داده‌ی زنده برای نمایش وضعیت تمرین روی استیج هیروی خانه.
@immutable
class DashboardHeroWorkoutState {
  const DashboardHeroWorkoutState({
    required this.eyebrow,
    required this.headline,
    required this.subtitle,
    required this.ctaLabel,
    required this.route,
    this.isActiveDraft = false,
    this.progress,
  });

  static const DashboardHeroWorkoutState ready = DashboardHeroWorkoutState(
    eyebrow: 'آماده برای تمرین',
    headline: 'تمرین امروز',
    subtitle: 'ست‌ها، وزنه‌ها و زمان استراحت را دقیق ثبت کنید',
    ctaLabel: 'شروع تمرین امروز',
    route: '/workout-log',
  );

  final String eyebrow;
  final String headline;
  final String subtitle;
  final String ctaLabel;
  final String route;
  final bool isActiveDraft;
  final double? progress;
}

/// استیج کانونی ورزشی صفحه خانه: تصویر تمام‌کادر دارک‌روم + تله‌متری زنده تمرین + CTA طلای قهرمانی.
class TodaysProgramSection extends StatefulWidget {
  const TodaysProgramSection({
    this.refreshToken = 0,
    this.initialState,
    super.key,
  });

  final int refreshToken;
  final DashboardHeroWorkoutState? initialState;

  @override
  State<TodaysProgramSection> createState() => _TodaysProgramSectionState();
}

class _TodaysProgramSectionState extends State<TodaysProgramSection> {
  static const _heroPhoto = 'images/log.png';
  static const _goldAccent = Color(0xFFF2B738);
  static const _goldInk = Color(0xFFF5C249);
  static const _obsidianInk = Color(0xFF0A0906);
  static const _heroWhite = Color(0xFFF5F4EF);
  static const _heroMuted = Color(0xFFD2D0C8);

  final LiveWorkoutSessionStore _draftStore = LiveWorkoutSessionStore();
  final WorkoutDailyLogService _logService = WorkoutDailyLogService();

  late DashboardHeroWorkoutState _state;
  bool _isNavigating = false;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState ?? DashboardHeroWorkoutState.ready;
    WorkoutActiveSessionStore.version.addListener(_onActiveSessionChanged);
    if (widget.initialState == null) {
      unawaited(_loadLiveState());
    }
  }

  @override
  void dispose() {
    WorkoutActiveSessionStore.version.removeListener(_onActiveSessionChanged);
    super.dispose();
  }

  void _onActiveSessionChanged() {
    if (!mounted || widget.initialState != null) return;
    unawaited(_loadLiveState());
  }

  @override
  void didUpdateWidget(TodaysProgramSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialState != null) {
      _state = widget.initialState!;
      return;
    }
    if (oldWidget.refreshToken != widget.refreshToken) {
      unawaited(_loadLiveState());
    }
  }

  Future<void> _loadLiveState() async {
    final id = ++_loadId;
    try {
      final userId = await AuthHelper.getCurrentUserId();
      if (userId == null || userId.isEmpty) {
        if (mounted && id == _loadId) {
          setState(() => _state = DashboardHeroWorkoutState.ready);
        }
        return;
      }

      final activeLog = await WorkoutActiveSessionStore.instance.load(
        userId,
        expectedDateKey: WorkoutActiveSessionStore.dateKeyOf(DateTime.now()),
      );
      if (id != _loadId) return;
      if (activeLog != null) {
        final elapsed = activeLog.computeElapsedSeconds();
        final mins = elapsed ~/ 60;
        final secs = elapsed % 60;
        final formattedTime =
            '${GymNumbers.digits(mins.toString().padLeft(2, '0'))}:${GymNumbers.digits(secs.toString().padLeft(2, '0'))}';
        if (!mounted || id != _loadId) return;
        setState(() {
          _state = DashboardHeroWorkoutState(
            eyebrow: activeLog.isPaused ? 'تمرین متوقف‌شده' : 'تمرین در حال اجرا',
            headline: activeLog.sessionTitle,
            subtitle: 'زمان سپری‌شده: $formattedTime',
            ctaLabel: 'ادامه تمرین',
            route: '/workout-log',
            isActiveDraft: true,
          );
        });
        return;
      }

      final draft = await _draftStore.loadDraft(userId);
      if (id != _loadId) return;

      if (draft != null &&
          ActiveWorkoutSessionService.draftHasProgress(draft.session)) {
        final session = draft.session;
        final focus = session.focus.trim().isNotEmpty
            ? session.focus.trim()
            : session.title.trim();
        final ratio = GymNumbers.ratio(session.completedSets, session.totalSets);
        final progress = session.totalSets > 0
            ? (session.completedSets / session.totalSets).clamp(0.0, 1.0)
            : 0.0;
        if (!mounted || id != _loadId) return;
        setState(() {
          _state = DashboardHeroWorkoutState(
            eyebrow: 'جلسه فعال',
            headline: focus.isNotEmpty ? focus : 'ادامه جلسه تمرین',
            subtitle: '$ratio ست انجام شده',
            ctaLabel: 'ادامه جلسه تمرین',
            route: '/live-workout',
            isActiveDraft: true,
            progress: progress,
          );
        });
        return;
      }

      final logs = await _logService.getUserDailyLogs(userId);
      if (id != _loadId) return;

      WorkoutDailyLog? last;
      for (final log in logs) {
        if (log.hasMeaningfulLoggedSets) {
          last = log;
          break;
        }
      }

      if (last == null) {
        if (mounted && id == _loadId) {
          setState(() => _state = DashboardHeroWorkoutState.ready);
        }
        return;
      }

      final session = last.sessions.isNotEmpty ? last.sessions.last : null;
      final day = (session?.day ?? '').trim();
      final when = _relativeDayLabel(last.logDate);

      if (!mounted || id != _loadId) return;
      setState(() {
        _state = DashboardHeroWorkoutState(
          eyebrow: 'آخرین تمرین · $when',
          headline: 'تمرین امروز',
          subtitle: day.isNotEmpty
              ? 'آخرین جلسه: $day'
              : 'ست‌ها، وزنه‌ها و زمان استراحت را دقیق ثبت کنید',
          ctaLabel: 'شروع تمرین امروز',
          route: '/workout-log',
        );
      });
    } catch (_) {
      if (mounted && id == _loadId) {
        setState(() => _state = DashboardHeroWorkoutState.ready);
      }
    }
  }

  static String _relativeDayLabel(DateTime date) {
    final today = DateTime.now();
    final a = DateTime(today.year, today.month, today.day);
    final b = DateTime(date.year, date.month, date.day);
    final diff = a.difference(b).inDays;
    if (diff <= 0) return 'امروز';
    if (diff == 1) return 'دیروز';
    if (diff < 7) return '${GymNumbers.integer(diff)} روز پیش';
    return GymNumbers.digits('${date.month}/${date.day}');
  }

  Future<void> _openTarget() async {
    if (_isNavigating) return;
    unawaited(HapticFeedback.selectionClick());
    WidgetSafetyUtils.safeSetState(this, () => _isNavigating = true);
    try {
      if (!mounted) return;
      await Navigator.pushNamed(context, _state.route);
      if (mounted && widget.initialState == null) {
        unawaited(_loadLiveState());
      }
    } finally {
      if (mounted) {
        WidgetSafetyUtils.safeSetState(this, () => _isNavigating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final state = _state;
    final ringBorderColor = t.isDark
        ? const Color(0x4DF2B738)
        : const Color(0x59C79221);

    return AbsorbPointer(
      absorbing: _isNavigating,
      child: Opacity(
        opacity: _isNavigating ? 0.78 : 1,
        child: Container(
          height: 236,
          decoration: BoxDecoration(
            color: t.heroSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: ringBorderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: t.isDark ? 0.36 : 0.14),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _openTarget,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // تصویر تمام‌کادر دارک‌روم ورزشکار (کادربندی به سمت چپ برای فضای منفی RTL در راست)
                  Image.asset(
                    _heroPhoto,
                    fit: BoxFit.cover,
                    alignment: const Alignment(-0.35, -0.15),
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => ColoredBox(color: t.heroSurface),
                  ),

                  // سایه‌پردازی جهت‌دار RTL: سمت راست عمیق و خوانا، سمت چپ نور و غبار گچ ورزشکار زنده
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [
                            Color(0xF508090B),
                            Color(0xD408090B),
                            Color(0x5208090B),
                            Color(0x1208090B),
                          ],
                          stops: [0.0, 0.38, 0.70, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // تثبیت کنتراست لبه پایین برای دکمه طلایی
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x0008090B),
                            Color(0x9908090B),
                            Color(0xEB08090B),
                          ],
                          stops: [0.46, 0.78, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // محتوای تحریریه و تله‌متری زنده
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          textDirection: TextDirection.rtl,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Row(
                                textDirection: TextDirection.rtl,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (state.isActiveDraft)
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: _goldAccent,
                                        shape: BoxShape.circle,
                                      ),
                                    )
                                  else
                                    const Icon(
                                      LucideIcons.flame,
                                      size: 14,
                                      color: _goldInk,
                                    ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      state.eyebrow,
                                      style: GymTypography.metaStrong.tabular
                                          .copyWith(
                                            fontSize: 12.5,
                                            color: _goldInk,
                                          ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textDirection: TextDirection.rtl,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (state.progress != null) ...[
                              const SizedBox(width: 12),
                              DecoratedBox(
                                decoration: const BoxDecoration(
                                  color: Color(0xC208090B),
                                  shape: BoxShape.circle,
                                ),
                                child: GymProgressRing(
                                  value: state.progress!,
                                  size: 52,
                                  strokeWidth: 5,
                                  color: _goldAccent,
                                  trackColor: const Color(0x38FFFFFF),
                                  labelColor: _heroWhite,
                                  label: GymNumbers.percent(
                                    state.progress! * 100,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const Spacer(),
                        // متن محدود به سمت راست تا هیچ‌وقت روی سوژه سمت چپ نیفتد
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: 0.68,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  state.headline,
                                  style: GymTypography.heroDisplay.copyWith(
                                    fontSize: 24,
                                    height: 1.2,
                                    color: _heroWhite,
                                    shadows: const [
                                      Shadow(
                                        color: Color(0x99000000),
                                        blurRadius: 10,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.rtl,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  state.subtitle,
                                  style: GymTypography.meta.tabular.copyWith(
                                    color: _heroMuted,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textDirection: TextDirection.rtl,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 46,
                          child: FilledButton.icon(
                            onPressed: _isNavigating ? null : _openTarget,
                            style: FilledButton.styleFrom(
                              backgroundColor: _goldAccent,
                              foregroundColor: _obsidianInk,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(13),
                              ),
                              textStyle: GymTypography.control,
                            ),
                            icon: _isNavigating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: _obsidianInk,
                                    ),
                                  )
                                : const Icon(LucideIcons.play, size: 17),
                            label: Text(state.ctaLabel),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
