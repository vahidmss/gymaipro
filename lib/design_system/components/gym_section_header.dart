import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Section header with optional subtitle and action button.
class GymSectionHeader extends StatelessWidget {
  const new({
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onActionTap,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: GymSpacing.sm),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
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
          if (actionLabel != null)
            TextButton(
              onPressed: onActionTap,
              style: TextButton.styleFrom(
                foregroundColor: t.inkAccent,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: GymSpacing.md,
                  vertical: GymSpacing.sm,
                ),
              ),
              child: Text(
                actionLabel!,
                style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
              ),
            ),
        ],
      ),
    );
  }
}
