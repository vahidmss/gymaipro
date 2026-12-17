import 'package:flutter/material.dart';
import 'package:gymaipro/achievements/models/achievement.dart';
import 'package:gymaipro/core/gamification_labels.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// کارت دستاورد — یک سطح تمیز، بدون چیپ‌های تزیینی و با متادیتای جدولی.
class AchievementCard extends StatelessWidget {
  const AchievementCard({required this.achievement, super.key, this.onTap});

  final Achievement achievement;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unlocked = achievement.isUnlocked;
    final statusAccent = unlocked ? t.inkAccent : t.textSecondary;

    final progressText = unlocked
        ? (achievement.unlockedAt != null
              ? 'باز شده · ${_timeAgo(achievement.unlockedAt!)}'
              : 'باز شده')
        : '${GymNumbers.ratio(achievement.currentValue, achievement.targetValue)} ${achievement.unit} · ${GymNumbers.percent(achievement.progressPercentage)}';

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: unlocked ? t.accentBorder : t.border),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: unlocked ? t.accentSoft : t.neutralFill,
                      ),
                      child: Icon(
                        unlocked ? LucideIcons.circleCheck : LucideIcons.award,
                        size: 20,
                        color: unlocked ? t.inkAccent : t.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            achievement.title,
                            style: GymTypography.bodyStrong.copyWith(
                              color: t.textPrimary,
                            ),
                            textDirection: TextDirection.rtl,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            achievement.description,
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                            textDirection: TextDirection.rtl,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '+${GymNumbers.integer(achievement.points)} ${GamificationLabels.points}',
                      style: GymTypography.metaStrong.tabular.copyWith(
                        color: unlocked ? t.inkAccent : t.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Text(
                      achievement.tier.displayName,
                      style: GymTypography.metaStrong.copyWith(
                        color: statusAccent,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '·',
                        style: GymTypography.meta.copyWith(
                          color: t.textTertiary,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        progressText,
                        style: GymTypography.meta.tabular.copyWith(
                          color: unlocked ? t.inkAccent : t.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                  ],
                ),
                if (!unlocked) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: achievement.progress,
                      minHeight: 4,
                      backgroundColor: t.neutralFill,
                      valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _timeAgo(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inDays > 30) return '${GymNumbers.integer(d.inDays ~/ 30)} ماه پیش';
    if (d.inDays > 0) return '${GymNumbers.integer(d.inDays)} روز پیش';
    if (d.inHours > 0) return '${GymNumbers.integer(d.inHours)} ساعت پیش';
    if (d.inMinutes > 0) return '${GymNumbers.integer(d.inMinutes)} دقیقه پیش';
    return 'همین الان';
  }
}
