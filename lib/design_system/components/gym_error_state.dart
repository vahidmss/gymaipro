import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_button.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Error state card with retry action.
class GymErrorState extends StatelessWidget {
  const new({
    required this.message,
    this.title = 'خطا',
    this.onRetry,
    this.retryLabel = 'تلاش دوباره',
    super.key,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: double.infinity,
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.danger.bg,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.danger.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(GymIcons.error, color: t.danger.fg, size: 20),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.start,
            style: GymTypography.body.copyWith(color: t.textSecondary),
          ),
          if (onRetry != null) ...<Widget>[
            const SizedBox(height: GymSpacing.lg),
            GymButton(
              label: retryLabel,
              variant: GymButtonVariant.secondary,
              size: GymButtonSize.compact,
              onPressed: onRetry,
            ),
          ],
        ],
      ),
    );
  }
}
