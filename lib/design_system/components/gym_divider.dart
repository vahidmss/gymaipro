import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Horizontal or vertical divider with optional label.
class GymDivider extends StatelessWidget {
  const new({
    this.label,
    this.vertical = false,
    this.spacing = GymSpacing.lg,
    super.key,
  });

  final String? label;
  final bool vertical;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (vertical) {
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: spacing),
        child: ColoredBox(color: t.borderSubtle, child: const SizedBox(width: 1)),
      );
    }

    if (label == null) {
      return Padding(
        padding: EdgeInsets.symmetric(vertical: spacing),
        child: Divider(color: t.borderSubtle, height: 1, thickness: 1),
      );
    }

    return Padding(
      padding: EdgeInsets.symmetric(vertical: spacing),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Divider(color: t.borderSubtle, height: 1, thickness: 1),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: GymSpacing.md),
            child: Text(
              label!,
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
          ),
          Expanded(
            child: Divider(color: t.borderSubtle, height: 1, thickness: 1),
          ),
        ],
      ),
    );
  }
}
