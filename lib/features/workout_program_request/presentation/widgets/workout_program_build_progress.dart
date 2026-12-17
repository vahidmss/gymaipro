import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// نیم‌صفحه وضعیت ساخت برنامه تمرینی با پیشرفت مرحله‌ای قطعی و بدون انیمیشن چرخه‌ای.
class WorkoutProgramBuildProgress extends StatefulWidget {
  const WorkoutProgramBuildProgress({
    required this.status,
    this.error,
    this.onDismissError,
    super.key,
  });

  /// `building` | `success` | `error`
  final String status;
  final String? error;
  final VoidCallback? onDismissError;

  @override
  State<WorkoutProgramBuildProgress> createState() =>
      _WorkoutProgramBuildProgressState();
}

class _WorkoutProgramBuildProgressState
    extends State<WorkoutProgramBuildProgress> {
  static const List<String> _stages = <String>[
    'در حال جمع‌آوری اطلاعات شما...',
    'تحلیل هدف، تجهیزات و سطح تجربه...',
    'طراحی جلسات تمرینی اختصاصی...',
    'انتخاب حرکات متناسب با شرایط شما...',
    'تنظیم ست‌ها و ترتیب تمرین...',
    'آماده‌سازی نسخه نهایی برنامه...',
  ];

  int _stageIndex = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.status == 'building') {
      _startStageRotation();
    }
  }

  @override
  void didUpdateWidget(covariant WorkoutProgramBuildProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status != 'building') {
      _timer?.cancel();
    } else if (oldWidget.status != 'building') {
      _startStageRotation();
    }
  }

  void _startStageRotation() {
    _timer?.cancel();
    _stageIndex = 0;
    _timer = Timer.periodic(const Duration(milliseconds: 2800), (_) {
      if (!mounted || widget.status != 'building') return;
      setState(() {
        if (_stageIndex < _stages.length - 1) {
          _stageIndex++;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reducedMotion = GymMotion.reduceMotion(context);
    final isBuilding = widget.status == 'building';
    final isError = widget.status == 'error';
    final stageClamped = _stageIndex.clamp(0, _stages.length - 1);
    final progressValue = isBuilding
        ? ((stageClamped + 1) / _stages.length).clamp(0.15, 0.94)
        : 1.0;

    final message = isError
        ? (widget.error ?? 'ساخت برنامه ممکن نشد.')
        : isBuilding
        ? _stages[stageClamped]
        : 'برنامه تمرینی شما آماده است.';

    final iconBg = isError
        ? t.danger.bg
        : isBuilding
        ? t.accentSoft
        : t.success.bg;
    final iconBorder = isError
        ? t.danger.border
        : isBuilding
        ? t.accentBorder
        : t.success.border;
    final iconColor = isError
        ? t.danger.fg
        : isBuilding
        ? t.inkAccent
        : t.success.fg;

    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: MediaQuery.sizeOf(context).height * 0.52,
          ),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: t.border)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: iconBg,
                      border: Border.all(color: iconBorder),
                    ),
                    child: Icon(
                      isError
                          ? LucideIcons.circleAlert
                          : isBuilding
                          ? LucideIcons.sparkles
                          : LucideIcons.circleCheck,
                      color: iconColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isError
                        ? 'ساخت برنامه متوقف شد'
                        : isBuilding
                        ? 'در حال طراحی برنامه تمرینی شما'
                        : 'برنامه آماده شد',
                    textAlign: TextAlign.center,
                    style: GymTypography.heading.copyWith(color: t.textPrimary),
                  ),
                  const SizedBox(height: 10),
                  AnimatedSwitcher(
                    duration: reducedMotion
                        ? Duration.zero
                        : GymMotion.standardDuration,
                    switchInCurve: GymMotion.curve,
                    switchOutCurve: GymMotion.curve,
                    child: Text(
                      message,
                      key: ValueKey<String>(message),
                      textAlign: TextAlign.center,
                      style: GymTypography.body.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (isBuilding) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(end: progressValue),
                        duration: reducedMotion
                            ? Duration.zero
                            : GymMotion.emphasizedDuration,
                        curve: GymMotion.curve,
                        builder: (context, value, _) {
                          return LinearProgressIndicator(
                            value: value,
                            minHeight: 6,
                            backgroundColor: t.neutralFill,
                            valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'ممکن است چند لحظه زمان ببرد. لطفاً این صفحه را نبندید.',
                      textAlign: TextAlign.center,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ] else if (isError) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: widget.onDismissError,
                        style: FilledButton.styleFrom(
                          backgroundColor: t.accent,
                          foregroundColor: t.onAccent,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: GymTypography.control,
                        ),
                        child: const Text('متوجه شدم'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
