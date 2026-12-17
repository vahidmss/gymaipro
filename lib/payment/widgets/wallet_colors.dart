import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// رنگ‌ها و تایپوگرافی یکپارچه برای بخش کیف پول بر پایه GymTokens.
abstract final class WalletColors {
  static bool isDark(BuildContext context) => context.tokens.isDark;

  static Color primaryText(BuildContext context) => context.tokens.textPrimary;

  static Color secondaryText(BuildContext context) =>
      context.tokens.textSecondary;

  static Color accent(BuildContext context) => context.tokens.inkAccent;

  static Color cardSurface(BuildContext context) => context.tokens.surface;

  static Color cardBorder(BuildContext context) => context.tokens.borderSubtle;

  static Color positive(BuildContext context) => context.tokens.success.fg;

  static Color negative(BuildContext context) => context.tokens.danger.fg;

  static TextStyle titleStyle(BuildContext context) =>
      GymTypography.heading.copyWith(color: primaryText(context));

  static TextStyle balanceStyle(BuildContext context) =>
      GymTypography.kpiHero.copyWith(color: accent(context));

  static TextStyle captionStyle(BuildContext context) =>
      GymTypography.meta.copyWith(color: secondaryText(context));
}
