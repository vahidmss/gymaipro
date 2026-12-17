import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

enum GymBadgeVariant { primary, success, warning, danger, info, neutral }

/// Compact semantic status badge using [GymTokens] tone triplets.
class GymBadge extends StatelessWidget {
  const new({
    required this.label,
    this.variant = GymBadgeVariant.neutral,
    this.icon,
    super.key,
  });

  final String label;
  final GymBadgeVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(GymTokens.of(context));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: GymRadius.pill,
        border: Border.all(color: tone.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: GymSpacing.md,
          vertical: GymSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 13, color: tone.fg),
              const SizedBox(width: GymSpacing.xs),
            ],
            Text(
              label,
              style: GymTypography.consoleDenseStrong.copyWith(color: tone.fg),
            ),
          ],
        ),
      ),
    );
  }

  GymTone _tone(GymTokens t) {
    return switch (variant) {
      GymBadgeVariant.primary => t.brand,
      GymBadgeVariant.success => t.success,
      GymBadgeVariant.warning => t.warning,
      GymBadgeVariant.danger => t.danger,
      GymBadgeVariant.info => t.info,
      GymBadgeVariant.neutral => t.neutral,
    };
  }
}
