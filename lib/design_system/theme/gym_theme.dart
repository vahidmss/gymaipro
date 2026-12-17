import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_colors.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// GymAI design system themes (Iron Obsidian dark & Warm Chalk light).
abstract final class GymTheme {
  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: GymTypography.fontFamily,
    scaffoldBackgroundColor: GymColors.background,
    colorScheme: const ColorScheme.dark(
      primary: GymColors.primary,
      onPrimary: GymColors.onPrimary,
      secondary: GymColors.primaryDark,
      onSecondary: Color(0xFFFFFFFF),
      surface: GymColors.surface,
      onSurface: GymColors.textPrimary,
      error: GymColors.danger,
      onError: Color(0xFF2C1215),
    ),
    textTheme: GymTypography.textThemeFor(GymColors.textPrimary),
    dividerColor: GymColors.divider,
    cardColor: GymColors.card,
    cardTheme: const CardThemeData(
      color: GymColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusXl,
        side: BorderSide(color: GymColors.borderSubtle),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: GymColors.primary,
        foregroundColor: GymColors.onPrimary,
        textStyle: GymTypography.button,
        shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusLg),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GymColors.primary,
        side: const BorderSide(color: GymColors.primary),
        textStyle: GymTypography.button.copyWith(color: GymColors.primary),
        shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusLg),
      ),
    ),
    iconTheme: const IconThemeData(color: GymColors.textPrimary),
    extensions: const <ThemeExtension<dynamic>>[
      GymTokens.dark,
      GymThemeExtension.dark,
    ],
  );

  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: GymTypography.fontFamily,
    scaffoldBackgroundColor: GymTokens.light.bg,
    colorScheme: ColorScheme.light(
      primary: GymTokens.light.accentFill,
      onPrimary: GymTokens.light.onAccent,
      secondary: GymTokens.light.accentStrong,
      onSecondary: GymTokens.light.onAccent,
      surface: GymTokens.light.surface,
      onSurface: GymTokens.light.textPrimary,
      error: GymTokens.light.danger.fg,
    ),
    textTheme: GymTypography.textThemeFor(GymTokens.light.textPrimary),
    dividerColor: GymTokens.light.border,
    cardColor: GymTokens.light.surface,
    cardTheme: CardThemeData(
      color: GymTokens.light.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusXl,
        side: BorderSide(color: GymTokens.light.borderSubtle),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: GymTokens.light.accentFill,
        foregroundColor: GymTokens.light.onAccent,
        textStyle: GymTypography.button,
        shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusLg),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GymTokens.light.inkAccent,
        side: BorderSide(color: GymTokens.light.accentBorder),
        textStyle: GymTypography.button.copyWith(
          color: GymTokens.light.inkAccent,
        ),
        shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusLg),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: GymTokens.light.inkAccent,
        textStyle: GymTypography.button.copyWith(
          color: GymTokens.light.inkAccent,
        ),
      ),
    ),
    iconTheme: IconThemeData(color: GymTokens.light.textPrimary),
    extensions: const <ThemeExtension<dynamic>>[
      GymTokens.light,
      GymThemeExtension.light,
    ],
  );

  static GymThemeExtension of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<GymThemeExtension>() ??
        (theme.brightness == Brightness.dark
            ? GymThemeExtension.dark
            : GymThemeExtension.light);
  }
}

/// Theme extension for design-system tokens accessible from widgets.
class GymThemeExtension extends ThemeExtension<GymThemeExtension> {
  const new({
    required this.background,
    required this.surface,
    required this.card,
    required this.primary,
    required this.textPrimary,
    required this.textSecondary,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
  });

  static const GymThemeExtension dark = GymThemeExtension(
    background: GymColors.background,
    surface: GymColors.surface,
    card: GymColors.card,
    primary: GymColors.primary,
    textPrimary: GymColors.textPrimary,
    textSecondary: GymColors.textSecondary,
    success: GymColors.success,
    warning: GymColors.warning,
    danger: GymColors.danger,
    info: GymColors.info,
  );

  static const GymThemeExtension light = GymThemeExtension(
    background: Color(0xFFF6F5F1),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    primary: Color(0xFFF2B738),
    textPrimary: Color(0xFF111317),
    textSecondary: Color(0xFF4B5059),
    success: Color(0xFF15803D),
    warning: Color(0xFFB45309),
    danger: Color(0xFFC62828),
    info: Color(0xFF1D4ED8),
  );

  final Color background;
  final Color surface;
  final Color card;
  final Color primary;
  final Color textPrimary;
  final Color textSecondary;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  @override
  GymThemeExtension copyWith({
    Color? background,
    Color? surface,
    Color? card,
    Color? primary,
    Color? textPrimary,
    Color? textSecondary,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
  }) {
    return GymThemeExtension(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      primary: primary ?? this.primary,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
    );
  }

  @override
  GymThemeExtension lerp(ThemeExtension<GymThemeExtension>? other, double t) {
    if (other is! GymThemeExtension) return this;
    return GymThemeExtension(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}
