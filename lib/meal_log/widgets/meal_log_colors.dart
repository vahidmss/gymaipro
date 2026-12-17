import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';

/// رنگ‌ها و تایپوگرافی خوانا برای ثبت رژیم غذایی — متصل به [GymTokens].
abstract final class MealLogColors {
  static bool isDark(BuildContext context) => GymTokens.of(context).isDark;

  static Color primaryText(BuildContext context) =>
      GymTokens.of(context).textPrimary;

  static Color secondaryText(BuildContext context) =>
      GymTokens.of(context).textSecondary;

  static Color mutedText(BuildContext context) =>
      GymTokens.of(context).textTertiary;

  static Color hintText(BuildContext context) =>
      GymTokens.of(context).textDisabled;

  static Color accent(BuildContext context) => GymTokens.of(context).accentFill;

  static Color iconOnSurface(BuildContext context) =>
      GymTokens.of(context).inkAccent;

  static Color labelAccent(BuildContext context) =>
      GymTokens.of(context).inkAccent;

  static Color chipText(BuildContext context, {required bool selected}) {
    final t = GymTokens.of(context);
    return selected ? t.inkAccent : t.textPrimary;
  }

  static Color sectionBackground(BuildContext context) =>
      GymTokens.of(context).surface;

  static Color panelBackground(BuildContext context) =>
      GymTokens.of(context).surfaceElevated;

  static Color chipFill(BuildContext context, {required bool selected}) {
    final t = GymTokens.of(context);
    return selected ? t.accentSoft : t.neutralFill;
  }

  static Color chipBorder(BuildContext context, {required bool selected}) {
    final t = GymTokens.of(context);
    return selected ? t.accentBorder : t.border;
  }

  static Color noteText(BuildContext context) =>
      GymTokens.of(context).warning.fg;

  static Color noteBackground(BuildContext context) =>
      GymTokens.of(context).warning.bg;

  static Color noteBorder(BuildContext context) =>
      GymTokens.of(context).warning.border;

  static Color inputFill(BuildContext context) =>
      GymTokens.of(context).surfaceElevated;

  /// Alias used by sheets/forms that prefer this name.
  static Color inputBackground(BuildContext context) => inputFill(context);

  static Color inputBorder(BuildContext context) =>
      GymTokens.of(context).border;

  static Color inputBorderFocused(BuildContext context) =>
      GymTokens.of(context).accentFill;

  static Color successSolid(BuildContext context) =>
      GymTokens.of(context).success.fg;

  static Color successText(BuildContext context) =>
      GymTokens.of(context).success.fg;

  static Color successBackground(BuildContext context) =>
      GymTokens.of(context).success.bg;

  static Color successBorder(BuildContext context) =>
      GymTokens.of(context).success.border;

  static Color warningText(BuildContext context) =>
      GymTokens.of(context).warning.fg;

  static Color warningBackground(BuildContext context) =>
      GymTokens.of(context).warning.bg;

  static Color warningBorder(BuildContext context) =>
      GymTokens.of(context).warning.border;

  static Color errorText(BuildContext context) =>
      GymTokens.of(context).danger.fg;

  static Color planAccent(BuildContext context) =>
      GymTokens.of(context).info.fg;

  static Color emptyHint(BuildContext context) =>
      GymTokens.of(context).textTertiary;

  static Color macroText(BuildContext context, Color macroColor) {
    final t = GymTokens.of(context);
    if (macroColor == AppTheme.proteinColor) return t.protein;
    if (macroColor == AppTheme.carbsColor) return t.carbs;
    if (macroColor == AppTheme.fatColor) return t.fat;
    return macroColor;
  }

  static Color onGoldSurface(BuildContext context) =>
      GymTokens.of(context).onAccent;
}

abstract final class MealLogTypography {
  static TextStyle sectionTitle(BuildContext context) =>
      GymTypography.heading.copyWith(color: MealLogColors.primaryText(context));

  static TextStyle mealTitle(BuildContext context) =>
      GymTypography.bodyStrong.copyWith(
        color: MealLogColors.primaryText(context),
      );

  static TextStyle foodName(BuildContext context) =>
      GymTypography.body.copyWith(color: MealLogColors.primaryText(context));

  static TextStyle caption(
    BuildContext context, {
    Color? color,
    FontWeight fontWeight = GymWeights.regular,
  }) => GymTypography.meta.copyWith(
    fontWeight: fontWeight,
    color: color ?? MealLogColors.secondaryText(context),
  );

  static TextStyle chip(BuildContext context, {required bool selected}) =>
      GymTypography.meta.copyWith(
        fontWeight: selected ? GymWeights.bold : GymWeights.regular,
        color: MealLogColors.chipText(context, selected: selected),
      );

  static TextStyle note(BuildContext context) => GymTypography.meta.copyWith(
    color: MealLogColors.noteText(context),
    height: 1.45,
  );

  static TextStyle statValue(BuildContext context, {Color? color}) =>
      GymTypography.metric.copyWith(
        color: color ?? MealLogColors.primaryText(context),
      );

  static TextStyle statLabel(BuildContext context) =>
      GymTypography.meta.copyWith(color: MealLogColors.secondaryText(context));
}
