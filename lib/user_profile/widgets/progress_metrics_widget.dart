import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_dialog.dart';
import 'package:gymaipro/design_system/components/gym_progress_bar.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/ranking/models/ranking_score_breakdown.dart';
import 'package:gymaipro/ranking/utils/score_help_texts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Widget برای نمایش جزئیات امتیازات (Progress Metrics)
class ProgressMetricsWidget extends StatelessWidget {
  const ProgressMetricsWidget({
    required this.breakdown,
    super.key,
  });

  final RankingScoreBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.barChart3, size: 18, color: t.inkAccent),
              const SizedBox(width: GymSpacing.sm),
              Text(
                'جزئیات امتیازات',
                style: GymTypography.heading.copyWith(color: t.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.xl),
          _buildProgressMetric(
            context,
            t,
            'فعالیت روزانه',
            breakdown.dailyActivitiesScore,
            RankingScoreBreakdown.maxDailyActivitiesScore,
            LucideIcons.activity,
            t.inkAccent,
            'امتیاز ${GymNumbers.integer(30)} روز گذشته',
            ScoreHelpTexts.dailyActivities,
          ),
          const SizedBox(height: GymSpacing.lg),
          _buildProgressMetric(
            context,
            t,
            'روزهای فعال',
            breakdown.activeDaysScore,
            RankingScoreBreakdown.maxActiveDaysScore,
            LucideIcons.calendarCheck,
            t.info.fg,
            '${GymNumbers.integer(breakdown.activeDays)} روز فعال در ماه',
            ScoreHelpTexts.activeDays,
          ),
          const SizedBox(height: GymSpacing.lg),
          _buildProgressMetric(
            context,
            t,
            'جلسات تمرین',
            breakdown.totalWorkoutsScore,
            RankingScoreBreakdown.maxTotalWorkoutsScore,
            LucideIcons.dumbbell,
            t.success.fg,
            '${GymNumbers.integer(breakdown.totalWorkouts)} جلسه',
            ScoreHelpTexts.workouts,
          ),
          const SizedBox(height: GymSpacing.lg),
          _buildProgressMetric(
            context,
            t,
            'وعده ثبت‌شده',
            breakdown.totalMealsScore,
            RankingScoreBreakdown.maxTotalMealsScore,
            LucideIcons.utensils,
            t.info.fg,
            '${GymNumbers.integer(breakdown.totalMeals)} وعده',
            ScoreHelpTexts.meals,
          ),
          const SizedBox(height: GymSpacing.lg),
          _buildProgressMetric(
            context,
            t,
            'مطالعه مقالات',
            breakdown.articlesReadScore,
            RankingScoreBreakdown.maxArticlesReadScore,
            LucideIcons.bookOpen,
            t.warning.fg,
            '${GymNumbers.integer(breakdown.articlesReadCount)} مقاله',
            ScoreHelpTexts.articlesRead,
          ),
        ],
      ),
    );
  }

  void _showScoreHelp(BuildContext context, String title, String body) {
    GymDialog.show<void>(
      context: context,
      title: title,
      message: body,
      primaryLabel: 'متوجه شدم',
    );
  }

  Widget _buildProgressMetric(
    BuildContext context,
    GymTokens t,
    String label,
    int score,
    int maxScore,
    IconData icon,
    Color tone,
    String subtitle,
    String helpBody,
  ) {
    final progress = maxScore > 0 ? (score / maxScore).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.neutralFill,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.borderSubtle),
              ),
              child: Icon(icon, size: 16, color: tone),
            ),
            const SizedBox(width: GymSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          label,
                          style: GymTypography.bodyStrong.copyWith(
                            color: t.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: GymSpacing.xs),
                      InkWell(
                        onTap: () => _showScoreHelp(context, label, helpBody),
                        borderRadius: GymRadius.pill,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            LucideIcons.helpCircle,
                            size: 16,
                            color: t.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    subtitle,
                    style: GymTypography.meta.tabular.copyWith(
                      color: t.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: GymSpacing.sm),
            Text(
              GymNumbers.ratio(score, maxScore),
              style: GymTypography.metaStrong.tabular.copyWith(color: tone),
            ),
          ],
        ),
        const SizedBox(height: GymSpacing.sm),
        GymProgressBar(
          value: progress,
          height: 6,
          color: tone,
          backgroundColor: t.neutralFill,
        ),
      ],
    );
  }
}
