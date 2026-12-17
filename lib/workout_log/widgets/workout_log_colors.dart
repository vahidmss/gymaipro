import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// رنگ‌ها و تایپوگرافی خوانا برای ثبت تمرین — متصل به [GymTokens].
abstract final class WorkoutLogColors {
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

  /// متن و آیکن روی پس‌زمینه — منطبق بر کنتراست تم فعال.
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

  static Color setsPanelBackground(BuildContext context) =>
      GymTokens.of(context).bgDeep;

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

  static Color inputBorder(BuildContext context) =>
      GymTokens.of(context).border;

  static Color inputBorderFocused(BuildContext context) =>
      GymTokens.of(context).accentFill;

  static Color setBadgeFill(BuildContext context, {required bool isSaved}) {
    final t = GymTokens.of(context);
    return isSaved ? t.success.fg : t.accentSoft;
  }

  static Color setBadgeText(BuildContext context, {required bool isSaved}) {
    final t = GymTokens.of(context);
    if (isSaved) return t.isDark ? t.bg : Colors.white;
    return t.inkAccent;
  }

  static Color successSolid(BuildContext context) =>
      GymTokens.of(context).success.fg;

  static Color successText(BuildContext context) =>
      GymTokens.of(context).success.fg;

  static Color successBackground(BuildContext context) =>
      GymTokens.of(context).success.bg;

  static Color successBorder(BuildContext context) =>
      GymTokens.of(context).success.border;

  static Color pendingDot(BuildContext context) =>
      GymTokens.of(context).textDisabled;

  static Color warningText(BuildContext context) =>
      GymTokens.of(context).warning.fg;

  static Color warningBackground(BuildContext context) =>
      GymTokens.of(context).warning.bg;

  static Color warningBorder(BuildContext context) =>
      GymTokens.of(context).warning.border;

  static Color dialogTitle(BuildContext context) =>
      WorkoutLogColors.primaryText(context);

  static Color dialogBody(BuildContext context) =>
      WorkoutLogColors.primaryText(context);

  static Color dialogMuted(BuildContext context) =>
      WorkoutLogColors.secondaryText(context);

  static Color onGoldSurface(BuildContext context) =>
      GymTokens.of(context).onAccent;

  static Color supersetAccent(BuildContext context) =>
      GymTokens.of(context).inkAccent;
}

abstract final class WorkoutLogTypography {
  static TextStyle exerciseTitle(BuildContext context) =>
      GymTypography.bodyStrong.copyWith(
        color: WorkoutLogColors.primaryText(context),
        height: 1.35,
      );

  static TextStyle fieldLabel(BuildContext context) =>
      GymTypography.metaStrong.copyWith(
        color: WorkoutLogColors.secondaryText(context),
      );

  static TextStyle inputValue(BuildContext context) =>
      GymTypography.bodyStrong.tabular.copyWith(
        color: WorkoutLogColors.primaryText(context),
      );

  static TextStyle inputHint(BuildContext context) =>
      GymTypography.body.copyWith(color: WorkoutLogColors.hintText(context));

  static TextStyle inputSuffix(BuildContext context) =>
      GymTypography.meta.copyWith(
        color: WorkoutLogColors.secondaryText(context),
      );

  static TextStyle caption(
    BuildContext context, {
    Color? color,
    FontWeight fontWeight = GymWeights.regular,
  }) => GymTypography.meta.copyWith(
    fontWeight: fontWeight,
    color: color ?? WorkoutLogColors.secondaryText(context),
  );

  static TextStyle note(BuildContext context) => GymTypography.meta.copyWith(
    color: WorkoutLogColors.noteText(context),
    height: 1.45,
  );

  static TextStyle sectionTitle(BuildContext context) =>
      GymTypography.heading.copyWith(
        color: WorkoutLogColors.primaryText(context),
      );

  static TextStyle chip(BuildContext context, {required bool selected}) =>
      GymTypography.meta.copyWith(
        fontWeight: selected ? GymWeights.bold : GymWeights.regular,
        color: WorkoutLogColors.chipText(context, selected: selected),
      );

  static TextStyle trainerLabel(BuildContext context) =>
      GymTypography.meta.copyWith(
        color: WorkoutLogColors.secondaryText(context),
      );

  static TextStyle trainerName(BuildContext context) =>
      GymTypography.heading.copyWith(
        color: WorkoutLogColors.primaryText(context),
        height: 1.25,
      );

  static TextStyle dialogTitle(BuildContext context) =>
      GymTypography.heading.copyWith(
        color: WorkoutLogColors.dialogTitle(context),
      );

  static TextStyle dialogBody(BuildContext context) =>
      GymTypography.body.copyWith(color: WorkoutLogColors.dialogBody(context));

  static TextStyle dialogMuted(BuildContext context) =>
      GymTypography.meta.copyWith(color: WorkoutLogColors.dialogMuted(context));
}
