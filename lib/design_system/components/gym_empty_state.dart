import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_button.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Empty state with icon, title, message, and optional action.
class GymEmptyState extends StatelessWidget {
  const new({
    required this.title,
    this.message,
    this.icon,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? message;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Padding(
      padding: GymSpacing.paddingXxl,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (icon != null)
            SizedBox(
              width: 64,
              height: 64,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.neutralFill,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.borderSubtle),
                ),
                child: Icon(icon, color: t.inkAccent, size: 28),
              ),
            ),
          if (icon != null) const SizedBox(height: GymSpacing.xl),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          if (message != null) ...<Widget>[
            const SizedBox(height: GymSpacing.sm),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: GymTypography.body.copyWith(color: t.textSecondary),
            ),
          ],
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: GymSpacing.xl),
            GymButton(
              label: actionLabel!,
              onPressed: onAction,
              fullWidth: true,
            ),
          ],
        ],
      ),
    );
  }
}
