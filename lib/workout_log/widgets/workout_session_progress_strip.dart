import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/workout_log/viewmodels/workout_log_viewmodel.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// نوار چسبان پیشرفت جلسه — سبک و بدون rebuild کل صفحه.
class WorkoutSessionProgressStrip extends StatelessWidget {
  const WorkoutSessionProgressStrip({
    required this.viewModel,
    this.onSessionTap,
    this.setupExpanded = false,
    this.restDefaultSeconds = 90,
    this.onRestSettingsTap,
    super.key,
  });

  final WorkoutLogViewModel viewModel;
  final VoidCallback? onSessionTap;
  final bool setupExpanded;

  /// ۰ = تایمر خاموش
  final int restDefaultSeconds;
  final VoidCallback? onRestSettingsTap;

  @override
  Widget build(BuildContext context) {
    final session = viewModel.selectedSession;
    if (session == null) return const SizedBox.shrink();
    final t = context.tokens;

    return ValueListenableBuilder<int>(
      valueListenable: viewModel.sessionProgressTick,
      builder: (context, _, __) {
        final counts = viewModel.sessionSetCounts;
        final completed = counts.$1;
        final total = counts.$2;
        final progress = total == 0 ? 0.0 : completed / total;
        final done = total > 0 && completed >= total;

        return Material(
          color: t.surface,
          elevation: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(14.w, 6.h, 12.w, 7.h),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.borderSubtle)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onSessionTap,
                          borderRadius: GymRadius.radiusSm,
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 4.h),
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    session.day,
                                    style: GymTypography.bodyStrong.copyWith(
                                      color: t.textPrimary,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (onSessionTap != null) ...[
                                  SizedBox(width: 4.w),
                                  Icon(
                                    setupExpanded
                                        ? LucideIcons.chevronUp
                                        : LucideIcons.chevronDown,
                                    size: 16,
                                    color: t.textSecondary,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      done
                          ? 'کامل'
                          : '${GymNumbers.integer(completed)} از ${GymNumbers.integer(total)} ست',
                      style: GymTypography.metaStrong
                          .copyWith(
                            color: done ? t.success.fg : t.textSecondary,
                          )
                          .tabular,
                    ),
                    if (onRestSettingsTap != null) ...[
                      SizedBox(width: 10.w),
                      Material(
                        color: restDefaultSeconds > 0
                            ? t.accentSoft
                            : Colors.transparent,
                        borderRadius: GymRadius.radiusSm,
                        child: InkWell(
                          onTap: onRestSettingsTap,
                          borderRadius: GymRadius.radiusSm,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: restDefaultSeconds > 0 ? 8.w : 6.w,
                              vertical: 5.h,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.timer,
                                  size: 15,
                                  color: restDefaultSeconds > 0
                                      ? t.inkAccent
                                      : t.textTertiary,
                                ),
                                if (restDefaultSeconds > 0) ...[
                                  SizedBox(width: 4.w),
                                  Text(
                                    GymNumbers.digits(
                                      _formatShort(restDefaultSeconds),
                                    ),
                                    style: GymTypography.metaStrong
                                        .copyWith(color: t.inkAccent)
                                        .tabular,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 6.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 4,
                    backgroundColor: t.neutralFill,
                    color: done ? t.success.fg : t.accent,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _formatShort(int seconds) {
    if (seconds % 60 == 0) return '${seconds ~/ 60}د';
    if (seconds < 60) return '$seconds ث';
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
