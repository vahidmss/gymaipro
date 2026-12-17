import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_card.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

enum GymMetricTrend { up, down, neutral }

/// Metric display tile with title, tabular value, subtitle, icon, and trend.
class GymMetricTile extends StatelessWidget {
  const new({
    required this.title,
    required this.value,
    this.subtitle,
    this.icon,
    this.trend,
    this.trendLabel,
    this.compact = false,
    super.key,
  });

  final String title;
  final String value;
  final String? subtitle;
  final IconData? icon;
  final GymMetricTrend? trend;
  final String? trendLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return GymCard(
      variant: compact ? GymCardVariant.compact : GymCardVariant.metric,
      child: Row(
        children: <Widget>[
          if (icon != null) ...<Widget>[
            SizedBox(
              width: compact ? 36 : 44,
              height: compact ? 36 : 44,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: compact
                      ? const BorderRadius.all(Radius.circular(10))
                      : GymRadius.radiusSm,
                  border: Border.all(color: t.accentBorder),
                ),
                child: Icon(
                  icon,
                  color: t.inkAccent,
                  size: compact ? 18 : 22,
                ),
              ),
            ),
            SizedBox(width: compact ? GymSpacing.md : GymSpacing.lg),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: GymSpacing.xs),
                Text(
                  value,
                  style: compact
                      ? GymTypography.heading.tabular.copyWith(
                          color: t.textPrimary,
                        )
                      : GymTypography.metric.tabular.copyWith(
                          color: t.textPrimary,
                        ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: GymSpacing.xs),
                  Text(
                    subtitle!,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          if (trend != null) _TrendBadge(trend: trend!, label: trendLabel),
        ],
      ),
    );
  }
}

class _TrendBadge extends StatelessWidget {
  const new({required this.trend, this.label});

  final GymMetricTrend trend;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = switch (trend) {
      GymMetricTrend.up => t.success.fg,
      GymMetricTrend.down => t.danger.fg,
      GymMetricTrend.neutral => t.textSecondary,
    };
    final icon = switch (trend) {
      GymMetricTrend.up => Icons.trending_up,
      GymMetricTrend.down => Icons.trending_down,
      GymMetricTrend.neutral => Icons.trending_flat,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Icon(icon, color: color, size: 18),
        if (label != null) ...<Widget>[
          const SizedBox(height: GymSpacing.xs),
          Text(
            label!,
            style: GymTypography.metaStrong.tabular.copyWith(color: color),
          ),
        ],
      ],
    );
  }
}
