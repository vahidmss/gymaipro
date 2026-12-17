import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

enum GymChipVariant { filled, outline, ghost }

/// Selectable or action chip using [GymTokens].
class GymChip extends StatelessWidget {
  const new({
    required this.label,
    this.onTap,
    this.selected = false,
    this.variant = GymChipVariant.outline,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final GymChipVariant variant;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final background = selected
        ? t.accentSoft
        : switch (variant) {
            GymChipVariant.filled => t.neutralFill,
            GymChipVariant.outline => t.surface,
            GymChipVariant.ghost => Colors.transparent,
          };

    final borderColor = selected
        ? t.accentBorder
        : switch (variant) {
            GymChipVariant.filled => t.borderSubtle,
            GymChipVariant.outline => t.border,
            GymChipVariant.ghost => Colors.transparent,
          };

    final textColor = selected ? t.inkAccent : t.textSecondary;

    return Material(
      color: background,
      borderRadius: GymRadius.pill,
      child: InkWell(
        onTap: onTap,
        borderRadius: GymRadius.pill,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: GymRadius.pill,
            border: borderColor == Colors.transparent
                ? null
                : Border.all(color: borderColor),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GymSpacing.lg,
              vertical: GymSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 15, color: textColor),
                  const SizedBox(width: GymSpacing.xs),
                ],
                Text(
                  label,
                  style: GymTypography.metaStrong.copyWith(color: textColor),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
