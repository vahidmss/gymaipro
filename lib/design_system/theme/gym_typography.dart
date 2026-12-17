import 'package:flutter/material.dart';

/// Strict 2-weight scale matching shipped IRANSans assets (400 & 700).
abstract final class GymWeights {
  static const FontWeight regular = FontWeight.w400;
  static const FontWeight bold = FontWeight.w700;
}

/// GymAI typography tokens — RTL-first, zero letterSpacing for Persian cursive
/// fidelity, strict `18 / 15 / 13` body scale + `12` dense console step.
abstract final class GymTypography {
  static const String fontFamily = 'IRANSans';
  static const TextDirection direction = TextDirection.rtl;

  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  // Display & brand roles
  static const TextStyle heroDisplay = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: GymWeights.bold,
    height: 1.25,
    letterSpacing: 0,
  );

  static const TextStyle kpiHero = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: GymWeights.bold,
    height: 1.15,
    letterSpacing: 0,
    fontFeatures: tabularFeatures,
  );

  static const TextStyle brandWordmark = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: GymWeights.bold,
    height: 1.25,
    letterSpacing: 0,
  );

  // Strict 3-size body scale (18 / 15 / 13)
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: GymWeights.bold,
    height: 1.35,
    letterSpacing: 0,
  );

  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: GymWeights.regular,
    height: 1.65,
    letterSpacing: 0,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: GymWeights.bold,
    height: 1.5,
    letterSpacing: 0,
  );

  static const TextStyle control = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    fontWeight: GymWeights.bold,
    height: 1.25,
    letterSpacing: 0,
  );

  static const TextStyle meta = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: GymWeights.regular,
    height: 1.45,
    letterSpacing: 0,
  );

  static const TextStyle metaStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: GymWeights.bold,
    height: 1.4,
    letterSpacing: 0,
  );

  // 4th dense console step (12px tabular)
  static const TextStyle consoleDense = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: GymWeights.regular,
    height: 1.4,
    letterSpacing: 0,
    fontFeatures: tabularFeatures,
  );

  static const TextStyle consoleDenseStrong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: GymWeights.bold,
    height: 1.35,
    letterSpacing: 0,
    fontFeatures: tabularFeatures,
  );

  // Backward-compatible aliases (all letterSpacing: 0, w400/w700 only)
  static const TextStyle display = heroDisplay;
  static const TextStyle headline = heroDisplay;
  static const TextStyle title = heading;
  static const TextStyle caption = meta;
  static const TextStyle overline = metaStrong;

  static const TextStyle metric = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: GymWeights.bold,
    height: 1.15,
    letterSpacing: 0,
    fontFeatures: tabularFeatures,
  );

  static const TextStyle button = control;

  /// Complete Material 3 [TextTheme] with zero Latin letterSpacing leaks.
  static TextTheme textThemeFor(Color textColor) {
    return TextTheme(
      displayLarge: kpiHero.copyWith(color: textColor),
      displayMedium: heroDisplay.copyWith(color: textColor),
      displaySmall: brandWordmark.copyWith(color: textColor),
      headlineLarge: heroDisplay.copyWith(color: textColor),
      headlineMedium: heading.copyWith(color: textColor),
      headlineSmall: heading.copyWith(color: textColor),
      titleLarge: heading.copyWith(color: textColor),
      titleMedium: bodyStrong.copyWith(color: textColor),
      titleSmall: metaStrong.copyWith(color: textColor),
      bodyLarge: body.copyWith(color: textColor),
      bodyMedium: body.copyWith(color: textColor),
      bodySmall: meta.copyWith(color: textColor),
      labelLarge: control.copyWith(color: textColor),
      labelMedium: metaStrong.copyWith(color: textColor),
      labelSmall: meta.copyWith(color: textColor),
    );
  }

  static const TextTheme textTheme = TextTheme(
    displayLarge: kpiHero,
    displayMedium: heroDisplay,
    displaySmall: brandWordmark,
    headlineLarge: heroDisplay,
    headlineMedium: heading,
    headlineSmall: heading,
    titleLarge: heading,
    titleMedium: bodyStrong,
    titleSmall: metaStrong,
    bodyLarge: body,
    bodyMedium: body,
    bodySmall: meta,
    labelLarge: control,
    labelMedium: metaStrong,
    labelSmall: meta,
  );
}

/// Concise modifiers for [TextStyle].
extension GymTextStyleX on TextStyle {
  TextStyle get tabular => copyWith(fontFeatures: GymTypography.tabularFeatures);

  TextStyle get bold => copyWith(fontWeight: GymWeights.bold);

  TextStyle get regular => copyWith(fontWeight: GymWeights.regular);
}
