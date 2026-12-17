import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Readable tabular typography for Live Workout (GymTokens-aware).
extension LiveWorkoutTheme on BuildContext {
  TextStyle get lwTitle => GymTypography.heading.copyWith(
        color: tokens.textPrimary,
      );

  TextStyle get lwExerciseName => GymTypography.heroDisplay.copyWith(
        fontSize: 22,
        color: tokens.textPrimary,
      );

  TextStyle get lwSection => GymTypography.heading.copyWith(
        fontSize: 16,
        color: tokens.textPrimary,
      );

  TextStyle get lwBody => GymTypography.body.copyWith(
        color: tokens.textPrimary,
      );

  TextStyle get lwBodyStrong => GymTypography.bodyStrong.copyWith(
        color: tokens.textPrimary,
      );

  TextStyle get lwCaption => GymTypography.meta.copyWith(
        color: tokens.textSecondary,
      );

  TextStyle get lwMetric => GymTypography.metric.copyWith(
        fontSize: 22,
        color: tokens.textPrimary,
      );
}

class LiveWorkoutSectionHeader extends StatelessWidget {
  const LiveWorkoutSectionHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: GymSpacing.md),
      child: Text(title, style: context.lwSection),
    );
  }
}
