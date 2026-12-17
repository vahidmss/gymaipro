import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Centered loading state with optional message.
class GymLoadingState extends StatelessWidget {
  const new({this.message, this.compact = false, super.key});

  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Padding(
      padding: compact ? GymSpacing.paddingLg : GymSpacing.paddingXxl,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: t.accent,
            ),
          ),
          if (message != null) ...<Widget>[
            const SizedBox(height: GymSpacing.lg),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: GymTypography.body.copyWith(color: t.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
