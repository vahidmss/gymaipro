import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

class AppTheme {
  // ============================================
  // فونت اصلی اپلیکیشن
  // ============================================
  static const String fontFamily = GymTypography.fontFamily;

  // ============================================
  // رنگ برند (Iron Obsidian & Championship Gold — کنتراست AAA)
  // ============================================
  static const Color goldColor = Color(0xFFF2B738);
  static const Color darkGold = Color(0xFF8C5A00);

  // ============================================
  // رنگ‌های Dark Mode (Iron Obsidian)
  // ============================================
  static const Color darkBackgroundColor = Color(0xFF08090B);
  static const Color darkCardColor = Color(0xFF121418);
  static const Color darkSurfaceElevated = Color(0xFF1A1D24);
  static const Color darkTextColor = Color(0xFFF5F4EF);
  static const Color darkTextSecondary = Color(0xFFA4A8B0);
  static const Color darkTextDisabled = Color(0xFF5A5F69);
  static const Color darkGreySeparator = Color(0xFF262A34);
  static const Color darkGreyGradient = Color(0xFF1A1D24);
  static const Color veryDarkBackground = Color(0xFF040506);

  // ============================================
  // رنگ‌های Light Mode (Warm Chalk & Championship Gold)
  // ============================================
  static const Color lightBackgroundColor = Color(0xFFF6F5F1);
  static const Color lightCardColor = Color(0xFFFFFFFF);
  static const Color lightTextColor = Color(0xFF111317);
  static const Color lightTextSecondary = Color(0xFF4B5059);
  static const Color lightSurfaceColor = Color(0xFFEFECE4);
  static const Color lightDividerColor = Color(0xFFDDD9CE);
  static const Color lightButtonBackground = Color(0xFFEFECE4);
  static const Color lightGradientStart = Color(0xFFF6F5F1);
  static const Color lightGradientEnd = Color(0xFFEFECE4);
  static const Color lightGoldGradient = Color(0xFFFBF3DF);
  static const Color goldTabIndicator = Color(0xFFF2B738);

  // ============================================
  // رنگ‌های خاکستری Material (برای placeholder)
  // ============================================
  static Color get grey300 => Colors.grey[300]!;
  static Color get grey600 => Colors.grey[600]!;

  // ============================================
  // رنگ‌های معنایی (برای استفاده در ماژول‌های دیگر)
  // ============================================
  static const Color errorColor = Color(0xFFE5484D);
  static const Color successColor = Color(0xFF15803D);
  static const Color onGoldColor = Color(0xFF111317);

  // رنگ‌های ماکرو (برای نمودارها)
  static const Color proteinColor = Color(0xFF15803D);
  static const Color carbsColor = Color(0xFF1D4ED8);
  static const Color fatColor = Color(0xFFC2410C);

  // رنگ‌های جایگزین برای primaryColor و accentColor
  static const Color primaryColor = goldColor;
  static const Color accentColor = goldColor;

  // ============================================
  // رنگ‌های قدیمی برای سازگاری (deprecated)
  // ============================================
  @Deprecated('Use AppThemeExtension.of(context).backgroundColor instead')
  static const Color backgroundColor = darkBackgroundColor;

  @Deprecated('Use AppThemeExtension.of(context).cardColor instead')
  static const Color cardColor = darkCardColor;

  @Deprecated('Use AppThemeExtension.of(context).textColor instead')
  static const Color textColor = darkTextColor;

  // ============================================
  // استایل‌های متن اصلی (بدون letterSpacing و فقط وزن‌های 400/700)
  // ============================================
  static const TextStyle headingStyle = TextStyle(
    fontSize: 20,
    fontWeight: GymWeights.bold,
    height: 1.3,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle subheadingStyle = TextStyle(
    color: goldColor,
    fontSize: 18,
    fontWeight: GymWeights.bold,
    height: 1.35,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle bodyStyle = TextStyle(
    fontSize: 15,
    fontWeight: GymWeights.regular,
    height: 1.65,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  // ============================================
  // استایل‌های دیالوگ (حداقل ۱۳px، بدون letterSpacing)
  // ============================================
  static const TextStyle dialogTitleStyle = TextStyle(
    fontSize: 18,
    fontWeight: GymWeights.bold,
    height: 1.35,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogSubtitleStyle = TextStyle(
    fontSize: 13,
    fontWeight: GymWeights.regular,
    height: 1.45,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogValueLabelStyle = TextStyle(
    fontSize: 13,
    fontWeight: GymWeights.bold,
    height: 1.4,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogValueStyle = TextStyle(
    fontSize: 32,
    fontWeight: GymWeights.bold,
    letterSpacing: 0,
    height: 1.15,
    fontFeatures: GymTypography.tabularFeatures,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogUnitStyle = TextStyle(
    color: goldColor,
    fontSize: 15,
    fontWeight: GymWeights.bold,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogDescriptionStyle = TextStyle(
    fontSize: 15,
    fontWeight: GymWeights.regular,
    height: 1.65,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogKeyPointsTitleStyle = TextStyle(
    color: goldColor,
    fontSize: 15,
    fontWeight: GymWeights.bold,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogKeyPointStyle = TextStyle(
    fontSize: 13,
    fontWeight: GymWeights.regular,
    height: 1.5,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  static const TextStyle dialogButtonStyle = TextStyle(
    fontWeight: GymWeights.bold,
    fontSize: 15,
    letterSpacing: 0,
    fontFamily: fontFamily,
  );

  // ============================================
  // دکوریشن‌های مشترک (legacy dark — ترجیحاً از context.tokens استفاده کنید)
  // ============================================
  @Deprecated('Use context.cardColor with BoxDecoration instead')
  static BoxDecoration cardDecoration = BoxDecoration(
    color: darkCardColor,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: darkGreySeparator),
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.12),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );

  static BoxDecoration gradientDecoration = BoxDecoration(
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: <Color>[darkGold, goldColor],
    ),
    borderRadius: BorderRadius.circular(16),
  );

  // ============================================
  // استایل دکمه‌ها
  // ============================================
  static ButtonStyle primaryButtonStyle = ElevatedButton.styleFrom(
    backgroundColor: goldColor,
    foregroundColor: onGoldColor,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    textStyle: GymTypography.control,
    elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
  );

  static ButtonStyle secondaryButtonStyle = ElevatedButton.styleFrom(
    backgroundColor: Colors.transparent,
    foregroundColor: goldColor,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
    textStyle: GymTypography.control,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: goldColor),
    ),
  );

  // ============================================
  // استایل فیلدهای ورودی (legacy — ترجیحاً context.goldTextFieldDecoration)
  // ============================================
  @Deprecated('Use context.goldTextFieldDecoration instead')
  static InputDecoration textFieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: GymTypography.meta.copyWith(color: darkTextSecondary),
      hintStyle: GymTypography.body.copyWith(color: darkTextDisabled),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: darkGreySeparator),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: goldColor, width: 1.5),
      ),
      filled: true,
      fillColor: darkCardColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  // ============================================
  // Status bar / navigation bar (single source of truth)
  // ============================================
  static SystemUiOverlayStyle systemOverlayStyleFor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    );
  }

  /// AppBarTheme for tab/shell pages. Always sets `systemOverlayStyle` so a
  /// transparent AppBar in light mode does not flip status icons to white.
  static AppBarTheme pageAppBarTheme(
    BuildContext context, {
    Color? backgroundColor,
    double elevation = 0,
  }) {
    final brightness = Theme.of(context).brightness;
    final t = context.tokens;
    return AppBarTheme(
      backgroundColor: backgroundColor ?? t.bg,
      foregroundColor: t.textPrimary,
      elevation: elevation,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      systemOverlayStyle: systemOverlayStyleFor(brightness),
      iconTheme: IconThemeData(color: t.textPrimary),
      titleTextStyle: GymTypography.heading.copyWith(color: t.textPrimary),
    );
  }

  // ============================================
  // تم‌های Material (بدون .sp/.r/.w/.h در مقداردهی استاتیک)
  // ============================================
  static ThemeData get darkTheme => darkGoldTheme;
  static ThemeData get lightTheme => lightGoldTheme;

  /// Light theme — Warm Chalk & Championship Gold.
  static ThemeData lightGoldTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: fontFamily,
    primaryColor: GymTokens.light.accentFill,
    scaffoldBackgroundColor: GymTokens.light.bg,
    colorScheme: ColorScheme.light(
      primary: GymTokens.light.accentFill,
      onPrimary: GymTokens.light.onAccent,
      secondary: GymTokens.light.accentStrong,
      onSecondary: GymTokens.light.onAccent,
      surface: GymTokens.light.surface,
      onSurface: GymTokens.light.textPrimary,
      surfaceContainerHighest: GymTokens.light.neutralFill,
      onSurfaceVariant: GymTokens.light.textSecondary,
      error: GymTokens.light.danger.fg,
    ),
    textTheme: GymTypography.textThemeFor(lightTextColor),
    iconTheme: IconThemeData(color: GymTokens.light.textPrimary),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: GymTokens.light.accentFill,
        foregroundColor: GymTokens.light.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: GymTypography.control,
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GymTokens.light.inkAccent,
        side: BorderSide(color: GymTokens.light.accentBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: GymTypography.control,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: GymTokens.light.inkAccent,
        textStyle: GymTypography.control,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: GymTokens.light.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: GymTokens.light.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: GymTokens.light.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: GymTokens.light.accentFill, width: 1.5),
      ),
      labelStyle: GymTypography.meta.copyWith(
        color: GymTokens.light.textSecondary,
      ),
      hintStyle: GymTypography.body.copyWith(
        color: GymTokens.light.textTertiary,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: GymTokens.light.surface,
      contentTextStyle: GymTypography.body.copyWith(
        color: GymTokens.light.textPrimary,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: GymTokens.light.border),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: GymTokens.light.bg,
      foregroundColor: GymTokens.light.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      systemOverlayStyle: systemOverlayStyleFor(Brightness.light),
      titleTextStyle: GymTypography.heading.copyWith(
        color: GymTokens.light.textPrimary,
      ),
      iconTheme: IconThemeData(color: GymTokens.light.textPrimary),
    ),
    cardTheme: CardThemeData(
      color: GymTokens.light.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: GymTokens.light.borderSubtle),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: GymTokens.light.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: GymTokens.light.border),
      ),
      titleTextStyle: GymTypography.heading.copyWith(
        color: GymTokens.light.textPrimary,
      ),
      contentTextStyle: GymTypography.body.copyWith(
        color: GymTokens.light.textSecondary,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: GymTokens.light.border,
      thickness: 1,
      space: 1,
    ),
    extensions: const <ThemeExtension<dynamic>>[
      GymTokens.light,
      GymThemeExtension.light,
    ],
  );

  // ============================================
  // دکوریشن استاندارد پس‌زمینه صفحات (single source of truth)
  // بدون گرادیان — بک‌گراند تخت برای لایت و دارک
  // ============================================
  static BoxDecoration get lightPageDecoration =>
      const BoxDecoration(color: lightBackgroundColor);

  /// Dark theme — Iron Obsidian & Championship Gold.
  static ThemeData darkGoldTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: fontFamily,
    primaryColor: GymTokens.dark.accentFill,
    scaffoldBackgroundColor: GymTokens.dark.bg,
    colorScheme: ColorScheme.dark(
      primary: GymTokens.dark.accentFill,
      onPrimary: GymTokens.dark.onAccent,
      secondary: GymTokens.dark.accentStrong,
      onSecondary: GymTokens.dark.onAccent,
      surface: GymTokens.dark.surface,
      onSurface: GymTokens.dark.textPrimary,
      surfaceContainerHighest: GymTokens.dark.surfaceElevated,
      onSurfaceVariant: GymTokens.dark.textSecondary,
      error: GymTokens.dark.danger.fg,
      onError: const Color(0xFF2C1215),
    ),
    textTheme: GymTypography.textThemeFor(darkTextColor),
    iconTheme: IconThemeData(color: GymTokens.dark.textPrimary),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: GymTokens.dark.accentFill,
        foregroundColor: GymTokens.dark.onAccent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: GymTypography.control,
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: GymTokens.dark.inkAccent,
        side: BorderSide(color: GymTokens.dark.accentBorder),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        textStyle: GymTypography.control,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: GymTokens.dark.inkAccent,
        textStyle: GymTypography.control,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? GymTokens.dark.onAccent
            : GymTokens.dark.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? GymTokens.dark.accentFill
            : GymTokens.dark.border,
      ),
      trackOutlineColor: const WidgetStatePropertyAll<Color>(
        Colors.transparent,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: GymTokens.dark.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: GymTokens.dark.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: GymTokens.dark.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: GymTokens.dark.accentFill, width: 1.5),
      ),
      labelStyle: GymTypography.meta.copyWith(
        color: GymTokens.dark.textSecondary,
      ),
      hintStyle: GymTypography.body.copyWith(
        color: GymTokens.dark.textTertiary,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: GymTokens.dark.surfaceElevated,
      contentTextStyle: GymTypography.body.copyWith(
        color: GymTokens.dark.textPrimary,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: GymTokens.dark.border),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: GymTokens.dark.bg,
      foregroundColor: GymTokens.dark.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      systemOverlayStyle: systemOverlayStyleFor(Brightness.dark),
      titleTextStyle: GymTypography.heading.copyWith(
        color: GymTokens.dark.textPrimary,
      ),
      iconTheme: IconThemeData(color: GymTokens.dark.textPrimary),
    ),
    cardTheme: CardThemeData(
      color: GymTokens.dark.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: GymTokens.dark.borderSubtle),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: GymTokens.dark.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: GymTokens.dark.border),
      ),
      titleTextStyle: GymTypography.heading.copyWith(
        color: GymTokens.dark.textPrimary,
      ),
      contentTextStyle: GymTypography.body.copyWith(
        color: GymTokens.dark.textSecondary,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: GymTokens.dark.border,
      thickness: 1,
      space: 1,
    ),
    extensions: const <ThemeExtension<dynamic>>[
      GymTokens.dark,
      GymThemeExtension.dark,
    ],
  );
}

// ============================================
// Extension برای دسترسی آسان به رنگ‌های تم (متصل به GymTokens)
// ============================================
extension AppThemeExtension on BuildContext {
  SystemUiOverlayStyle get systemOverlayStyle =>
      AppTheme.systemOverlayStyleFor(Theme.of(this).brightness);

  // رنگ‌های اصلی بر اساس GymTokens
  Color get backgroundColor => tokens.bg;

  Color get cardColor => tokens.surface;

  Color get surfaceElevated => tokens.surfaceElevated;

  Color get textColor => tokens.textPrimary;

  Color get textSecondary => tokens.textSecondary;

  Color get textDisabled => tokens.textDisabled;

  // رنگ‌های جداکننده بر اساس تم
  Color get separatorColor => tokens.border;

  // رنگ‌های gradient بر اساس تم
  Color get gradientStartColor => tokens.neutralFill;

  // رنگ پس‌زمینه عمیق‌تر
  Color get veryDarkBackground => tokens.bgDeep;

  // رنگ‌های دکمه بر اساس تم
  Color get buttonBackground => tokens.neutralFill;

  Color get buttonText => tokens.textPrimary;

  // دکوریشن استاندارد پس‌زمینه صفحه (همه تب‌ها از این استفاده می‌کنند)
  BoxDecoration get pageDecoration => BoxDecoration(color: tokens.bg);

  // استایل یکپارچه هدرها
  Color get headerBackgroundColor => tokens.chrome;

  Color get headerShadowColor => isDark
      ? Colors.black.withValues(alpha: 0.2)
      : Colors.black.withValues(alpha: 0.05);

  BoxDecoration get headerContainerDecoration => BoxDecoration(
    color: headerBackgroundColor,
    border: Border(bottom: BorderSide(color: tokens.borderSubtle)),
    boxShadow: <BoxShadow>[
      BoxShadow(
        color: headerShadowColor,
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );

  TextStyle headerTitleStyle({
    double? fontSize,
    FontWeight fontWeight = GymWeights.bold,
  }) {
    return TextStyle(
      color: tokens.textPrimary,
      fontSize: fontSize ?? 18,
      fontWeight: fontWeight,
      letterSpacing: 0,
      fontFamily: AppTheme.fontFamily,
    );
  }

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Ink / selected chrome — Kinetic Jade-Teal tuned per mode.
  Color get inkAccent => tokens.inkAccent;

  /// Filled action disc (play, primary CTA circle).
  Color get actionFill => tokens.accentFill;

  Color get actionOnFill => tokens.onAccent;

  // رنگ‌های gradient برند بر اساس تم
  List<Color> get goldGradientColors => <Color>[
    tokens.accentStrong,
    tokens.accentFill,
  ];

  // رنگ‌های placeholder برای تصاویر
  Color get placeholderColor => tokens.neutralFill;

  Color get placeholderIconColor => tokens.textTertiary;

  /// عنوان استاندارد تم‌آگاه
  TextStyle get headingStyle =>
      AppTheme.headingStyle.copyWith(color: tokens.textPrimary);

  /// بدنهٔ ثانویه تم‌آگاه
  TextStyle get bodyStyle =>
      AppTheme.bodyStyle.copyWith(color: tokens.textSecondary);

  TextStyle get dialogTitleStyle =>
      AppTheme.dialogTitleStyle.copyWith(color: tokens.textPrimary);

  TextStyle get dialogSubtitleStyle =>
      AppTheme.dialogSubtitleStyle.copyWith(color: tokens.textSecondary);

  TextStyle get dialogValueLabelStyle =>
      AppTheme.dialogValueLabelStyle.copyWith(color: tokens.textSecondary);

  TextStyle get dialogValueStyle =>
      AppTheme.dialogValueStyle.copyWith(color: tokens.textPrimary);

  TextStyle get dialogDescriptionStyle =>
      AppTheme.dialogDescriptionStyle.copyWith(color: tokens.textSecondary);

  TextStyle get dialogKeyPointStyle =>
      AppTheme.dialogKeyPointStyle.copyWith(color: tokens.textPrimary);

  InputDecoration goldTextFieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: GymTypography.meta.copyWith(color: tokens.textSecondary),
      hintStyle: GymTypography.body.copyWith(color: tokens.textTertiary),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: tokens.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: tokens.accentFill, width: 1.5),
      ),
      filled: true,
      fillColor: tokens.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
