import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Bridges feature widgets to [GymTokens] (light/dark aware).
extension GymThemeContext on BuildContext {
  bool get gymIsDark => GymTokens.of(this).isDark;

  Color get gymBackground => GymTokens.of(this).bg;

  Color get gymSurface => GymTokens.of(this).surface;

  Color get gymCard => GymTokens.of(this).surface;

  Color get gymElevated => GymTokens.of(this).surfaceElevated;

  Color get gymTextPrimary => GymTokens.of(this).textPrimary;

  Color get gymTextSecondary => GymTokens.of(this).textSecondary;

  Color get gymTextTertiary => GymTokens.of(this).textTertiary;

  Color get gymTextDisabled => GymTokens.of(this).textDisabled;

  /// Primary interactive brand accent (Kinetic Jade-Teal).
  Color get gymPrimary => GymTokens.of(this).accentFill;

  /// Legacy accent alias mapped to Kinetic Jade-Teal.
  Color get gymGold => GymTokens.of(this).accentFill;

  Color get gymBorderSubtle => GymTokens.of(this).borderSubtle;

  Color get gymBorder => GymTokens.of(this).border;

  Color get gymWarningMuted => GymTokens.of(this).warning.bg;

  Color get gymWarning => GymTokens.of(this).warning.fg;

  Color get gymSuccess => GymTokens.of(this).success.fg;

  Color get gymDanger => GymTokens.of(this).danger.fg;

  Color get gymInfo => GymTokens.of(this).info.fg;

  Color get gymNeutralFill => GymTokens.of(this).neutralFill;

  Color get gymSkeletonBase => GymTokens.of(this).skeletonBase;

  Color get gymSkeletonHighlight => GymTokens.of(this).skeletonHighlight;

  TextStyle gymTextStyle({
    required double fontSize,
    FontWeight fontWeight = GymWeights.regular,
    double height = 1.5,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: GymTypography.fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
      letterSpacing: 0,
      color: color ?? gymTextPrimary,
    );
  }
}
