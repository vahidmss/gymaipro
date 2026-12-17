import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/workout_log/widgets/workout_log_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// انتخاب کاربر وقتی وسط استراحت می‌خواهد ست بعدی را ثبت کند.
enum RestStillActiveChoice {
  /// تایمر ادامه؛ ثبت انجام نشود
  wait,

  /// استراحت رد شود و ثبت ادامه یابد
  skipAndSave,
}

/// نوار استراحت — داک نزدیک اکشن (بالای نام‌پد)، نه FAB.
class WorkoutRestTimerBar extends StatefulWidget {
  const WorkoutRestTimerBar({
    required this.remainingSeconds,
    required this.totalSeconds,
    required this.isRunning,
    required this.onTogglePause,
    required this.onMinus15,
    required this.onPlus15,
    required this.onSkip,
    this.attentionToken = 0,
    super.key,
  });

  final int remainingSeconds;
  final int totalSeconds;
  final bool isRunning;
  final VoidCallback onTogglePause;
  final VoidCallback onMinus15;
  final VoidCallback onPlus15;
  final VoidCallback onSkip;

  /// با افزایش، یک پالس توجه کوتاه اجرا می‌شود.
  final int attentionToken;

  static String format(int totalSeconds) {
    final m = totalSeconds ~/ 60;
    final s = totalSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  State<WorkoutRestTimerBar> createState() => _WorkoutRestTimerBarState();
}

class _WorkoutRestTimerBarState extends State<WorkoutRestTimerBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
  }

  @override
  void didUpdateWidget(covariant WorkoutRestTimerBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.attentionToken != oldWidget.attentionToken &&
        widget.attentionToken > 0) {
      if (!GymMotion.reduceMotion(context)) {
        _pulse.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final progress = widget.totalSeconds <= 0
        ? 0.0
        : (widget.remainingSeconds / widget.totalSeconds).clamp(0.0, 1.0);
    final accent = t.success.fg;
    final bg = t.surface;

    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final animVal = GymMotion.reduceMotion(context)
            ? 0.0
            : GymMotion.curve.transform(_pulse.value);
        final pulseStrength = 1.0 - animVal;
        final isPulsing = _pulse.isAnimating;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: isPulsing
                ? Color.lerp(bg, t.success.bg, pulseStrength * 0.6)
                : bg,
            border: Border(
              top: BorderSide(
                color: isPulsing
                    ? Color.lerp(t.borderSubtle, accent, pulseStrength)!
                    : t.borderSubtle,
              ),
            ),
          ),
          child: child,
        );
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRect(
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 3,
              backgroundColor: t.neutralFill,
              color: accent,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12.w, 6.h, 6.w, 6.h),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: t.success.bg,
                    borderRadius: GymRadius.radiusSm,
                    border: Border.all(color: t.success.border),
                  ),
                  alignment: Alignment.center,
                  child: Icon(LucideIcons.timer, size: 15, color: accent),
                ),
                SizedBox(width: 8.w),
                Text(
                  'استراحت',
                  style: GymTypography.metaStrong.copyWith(color: accent),
                ),
                const Spacer(),
                _ChipButton(label: '−۱۵', onTap: widget.onMinus15),
                SizedBox(width: 8.w),
                Text(
                  GymNumbers.digits(
                    WorkoutRestTimerBar.format(widget.remainingSeconds),
                  ),
                  textDirection: TextDirection.ltr,
                  style: GymTypography.heading
                      .copyWith(color: t.textPrimary, height: 1)
                      .tabular,
                ),
                SizedBox(width: 8.w),
                _ChipButton(label: '+۱۵', onTap: widget.onPlus15),
                SizedBox(width: 4.w),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  tooltip: widget.isRunning ? 'توقف' : 'ادامه',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    widget.onTogglePause();
                  },
                  icon: Icon(
                    widget.isRunning ? LucideIcons.pause : LucideIcons.play,
                    size: 18,
                    color: t.textSecondary,
                  ),
                ),
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  tooltip: 'رد کردن',
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    widget.onSkip();
                  },
                  icon: Icon(
                    LucideIcons.x,
                    size: 18,
                    color: t.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: t.neutralFill,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusSm,
        side: BorderSide(color: t.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          constraints: const BoxConstraints(minWidth: 42, minHeight: 38),
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
          alignment: Alignment.center,
          child: Text(
            label,
            textDirection: TextDirection.ltr,
            style: GymTypography.metaStrong
                .copyWith(color: t.textSecondary)
                .tabular,
          ),
        ),
      ),
    );
  }
}

/// شیت کوتاه وقتی کاربر وسط استراحت می‌خواهد ست ثبت کند — بدون قفل کردن ثبت اجباری.
Future<RestStillActiveChoice?> showRestStillActiveSheet(
  BuildContext context, {
  required int remainingSeconds,
}) {
  return showModalBottomSheet<RestStillActiveChoice>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16.w,
            0,
            16.w,
            12.h + MediaQuery.paddingOf(ctx).bottom,
          ),
          child: Material(
            color: WorkoutLogColors.sectionBackground(ctx),
            borderRadius: BorderRadius.circular(18.r),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 14.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36.w,
                        height: 36.w,
                        decoration: BoxDecoration(
                          color: WorkoutLogColors.successSolid(ctx)
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          LucideIcons.timer,
                          size: 17.sp,
                          color: WorkoutLogColors.successText(ctx),
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'استراحت هنوز تموم نشده',
                              style: WorkoutLogTypography.sectionTitle(ctx)
                                  .copyWith(fontSize: 14.5.sp),
                            ),
                            SizedBox(height: 2.h),
                            Text.rich(
                              TextSpan(
                                style: WorkoutLogTypography.caption(
                                  ctx,
                                  color: WorkoutLogColors.mutedText(ctx),
                                ),
                                children: [
                                  const TextSpan(text: 'حدود '),
                                  TextSpan(
                                    text: WorkoutRestTimerBar.format(
                                      remainingSeconds,
                                    ),
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontWeight: FontWeight.w900,
                                      color: WorkoutLogColors.successText(ctx),
                                    ),
                                  ),
                                  const TextSpan(text: ' مانده'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  FilledButton(
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      Navigator.pop(ctx, RestStillActiveChoice.skipAndSave);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: WorkoutLogColors.successSolid(ctx),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      'رد کردن و ثبت ست',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5.sp,
                      ),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx, RestStillActiveChoice.wait);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: WorkoutLogColors.secondaryText(ctx),
                      padding: EdgeInsets.symmetric(vertical: 10.h),
                    ),
                    child: Text(
                      'صبر می‌کنم',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// انتخاب سریع مدت استراحت پیش‌فرض (۰ = خاموش).
Future<int?> showRestDurationPicker(
  BuildContext context, {
  required int currentSeconds,
}) {
  const options = <(int, String)>[
    (0, 'خاموش'),
    (60, '۶۰ ث'),
    (90, '۹۰ ث'),
    (120, '۲ دقیقه'),
    (180, '۳ دقیقه'),
  ];

  return showModalBottomSheet<int>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16.w,
            0,
            16.w,
            12.h + MediaQuery.paddingOf(ctx).bottom,
          ),
          child: Material(
            color: WorkoutLogColors.sectionBackground(ctx),
            borderRadius: BorderRadius.circular(16.r),
            child: Padding(
              padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 10.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'استراحت بین ست‌ها',
                    style: WorkoutLogTypography.sectionTitle(ctx),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'بعد از ثبت هر ست، تایمر خودکار شروع می‌شود',
                    style: WorkoutLogTypography.caption(
                      ctx,
                      color: WorkoutLogColors.mutedText(ctx),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: 12.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    alignment: WrapAlignment.center,
                    children: [
                      for (final (seconds, label) in options)
                        _DurationChoice(
                          label: label,
                          selected: currentSeconds == seconds,
                          onTap: () => Navigator.pop(ctx, seconds),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _DurationChoice extends StatelessWidget {
  const _DurationChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: selected ? t.accentSoft : t.neutralFill,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusSm,
        side: BorderSide(color: selected ? t.accentBorder : t.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          child: Text(
            label,
            style: GymTypography.metaStrong
                .copyWith(color: selected ? t.inkAccent : t.textPrimary)
                .tabular,
          ),
        ),
      ),
    );
  }
}
