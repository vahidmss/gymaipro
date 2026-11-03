import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class AppTheme {
  // ============================================
  // فونت اصلی اپلیکیشن
  // ============================================
  static const String fontFamily = 'IRANSans';

  // ============================================
  // رنگ‌های طلایی (مشترک بین light و dark)
  // ============================================
  static const Color goldColor = Color(0xFFD4AF37);
  static const Color darkGold = Color(0xFFB8860B);

  // ============================================
  // رنگ‌های Dark Mode
  // مشکیِ مطلق نه — سطح گرمِ خیلی تیره + کارت کمی روشن‌تر (سلسله‌مراتب نرم)
  // ============================================
  static const Color darkBackgroundColor = Color(0xFF0B0D0F);
  static const Color darkCardColor = Color(0xFF14171A);
  static const Color darkSurfaceElevated = Color(0xFF1A1E22);
  static const Color darkTextColor = Color(0xFFF5F6F7);
  static const Color darkTextSecondary = Color(0xFFA6ADB4);
  static const Color darkTextDisabled = Color(0xFF626970);
  static const Color darkGreySeparator = Color(0xFF252A2F);
  static const Color darkGreyGradient = Color(0xFF20252A);
  static const Color veryDarkBackground = Color(0xFF080A0C);

  // ============================================
  // رنگ‌های Light Mode — گرمِ ملایم، کم‌زرد (بازطراحی)
  // ============================================
  static const Color lightBackgroundColor = Color(
    0xFFF5F2EA,
  ); // پس‌زمینهٔ گرم ولی تمیز
  static const Color lightCardColor = Color(
    0xFFFFFFFF,
  ); // کارت سفید برای کنتراست واضح
  static const Color lightTextColor = Color(0xFF111111);
  static const Color lightTextSecondary = Color(0xFF3D3D3D);
  static const Color lightSurfaceColor = Color(0xFFF9F6F0);
  static const Color lightDividerColor = Color(
    0xFFE6E1D6,
  ); // جداکنندهٔ خنثی‌گرم
  static const Color lightButtonBackground = Color(0xFFF0EBE3);
  static const Color lightGradientStart = Color(0xFFEDE6DA);
  static const Color lightGradientEnd = Color(0xFFE0D2B5);
  static const Color lightGoldGradient = Color(0xFFF5E6C0);
  static const Color goldTabIndicator = Color(
    0xFFE7B628,
  ); // خط طلایی زیر تب فعال

  // ============================================
  // رنگ‌های خاکستری Material (برای placeholder)
  // ============================================
  static Color get grey300 => Colors.grey[300]!;
  static Color get grey600 => Colors.grey[600]!;

  // ============================================
  // رنگ‌های معنایی (برای استفاده در ماژول‌های دیگر)
  // ============================================
  static const Color errorColor = Color(0xFFFF6B6B);
  static const Color successColor = Color(0xFF42C878);
  static const Color onGoldColor = Color(0xFF0A0A0A); // رنگ تیره روی طلایی

  // رنگ‌های ماکرو (برای نمودارها)
  static const Color proteinColor = Color(0xFF2E7D32); // سبز
  static const Color carbsColor = Color(0xFF1565C0); // آبی
  static const Color fatColor = Color(0xFFEF6C00); // نارنجی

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
  // استایل‌های متن اصلی
  // رنگ عمداً ست نشده تا از Theme / DefaultTextStyle ارث ببرد.
  // برای رنگ صریح از context.headingStyle / context.bodyStyle استفاده کنید.
  // ============================================
  static TextStyle headingStyle = TextStyle(
    fontSize: 24.sp,
    fontWeight: FontWeight.bold,
    fontFamily: fontFamily,
  );

  static TextStyle subheadingStyle = TextStyle(
    color: goldColor,
    fontSize: 18.sp,
    fontWeight: FontWeight.w600,
    fontFamily: fontFamily,
  );

  static TextStyle bodyStyle = TextStyle(
    fontSize: 14.sp,
    fontFamily: fontFamily,
  );

  // ============================================
  // استایل‌های دیالوگ (سایز/وزن؛ رنگ از context.dialog* بگیرید)
  // ============================================
  static TextStyle dialogTitleStyle = TextStyle(
    fontSize: 18.sp,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.3,
    fontFamily: fontFamily,
  );

  static TextStyle dialogSubtitleStyle = TextStyle(
    fontSize: 11.sp,
    fontWeight: FontWeight.w500,
    fontFamily: fontFamily,
  );

  static TextStyle dialogValueLabelStyle = TextStyle(
    fontSize: 10.sp,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.3,
    fontFamily: fontFamily,
  );

  static TextStyle dialogValueStyle = TextStyle(
    fontSize: 32.sp,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.8,
    height: 1.1,
    fontFamily: fontFamily,
  );

  static TextStyle dialogUnitStyle = TextStyle(
    color: goldColor,
    fontSize: 14.sp,
    fontWeight: FontWeight.w600,
    fontFamily: fontFamily,
  );

  static TextStyle dialogDescriptionStyle = TextStyle(
    fontSize: 13.sp,
    height: 1.7,
    letterSpacing: 0.2,
    fontFamily: fontFamily,
  );

  static TextStyle dialogKeyPointsTitleStyle = TextStyle(
    color: goldColor,
    fontSize: 13.sp,
    fontWeight: FontWeight.bold,
    letterSpacing: 0.3,
    fontFamily: fontFamily,
  );

  static TextStyle dialogKeyPointStyle = TextStyle(
    fontSize: 12.sp,
    height: 1.5,
    fontFamily: fontFamily,
  );

  static TextStyle dialogButtonStyle = TextStyle(
    fontWeight: FontWeight.bold,
    fontSize: 14.sp,
    letterSpacing: 0.3,
    fontFamily: fontFamily,
  );

  // ============================================
  // دکوریشن‌های مشترک (legacy dark — ترجیحاً از context.cardColor استفاده کنید)
  // ============================================
  @Deprecated('Use context.cardColor with BoxDecoration instead')
  static BoxDecoration cardDecoration = BoxDecoration(
    color: darkCardColor,
    borderRadius: BorderRadius.circular(20.r),
    border: Border.all(color: goldColor.withValues(alpha: 0.1)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.1),
        blurRadius: 8.r,
        offset: Offset(0.w, 4.h),
      ),
    ],
  );

  static BoxDecoration gradientDecoration = BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [darkGold, goldColor, goldColor.withValues(alpha: 0.1)],
    ),
    borderRadius: BorderRadius.circular(20.r),
  );

  // ============================================
  // استایل دکمه‌ها
  // ============================================
  static ButtonStyle primaryButtonStyle = ElevatedButton.styleFrom(
    backgroundColor: goldColor,
    foregroundColor: onGoldColor,
    padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.r)),
  );

  static ButtonStyle secondaryButtonStyle = ElevatedButton.styleFrom(
    backgroundColor: Colors.transparent,
    foregroundColor: goldColor,
    padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 16),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(15.r),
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
      labelStyle: TextStyle(color: darkTextColor.withValues(alpha: 0.55)),
      hintStyle: TextStyle(color: darkTextColor.withValues(alpha: 0.45)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15.r),
        borderSide: BorderSide(color: goldColor.withValues(alpha: 0.25)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15.r),
        borderSide: const BorderSide(color: goldColor),
      ),
      filled: true,
      fillColor: darkCardColor,
      contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16),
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

  /// AppBarTheme for tab/shell pages. Always sets [systemOverlayStyle] so a
  /// transparent AppBar in light mode does not flip status icons to white.
  static AppBarTheme pageAppBarTheme(
    BuildContext context, {
    Color? backgroundColor,
    double elevation = 0,
  }) {
    final brightness = Theme.of(context).brightness;
    return AppBarTheme(
      backgroundColor: backgroundColor ?? context.backgroundColor,
      foregroundColor: context.textColor,
      elevation: elevation,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: brightness == Brightness.dark
          ? Colors.transparent
          : Colors.black.withValues(alpha: 0.06),
      systemOverlayStyle: systemOverlayStyleFor(brightness),
      iconTheme: IconThemeData(color: context.textColor),
      titleTextStyle: TextStyle(
        color: context.textColor,
        fontWeight: FontWeight.bold,
        fontSize: 18.sp,
        fontFamily: fontFamily,
      ),
    );
  }

  // ============================================
  // تم‌های Material
  // ============================================
  static ThemeData get darkTheme => darkGoldTheme;
  static ThemeData get lightTheme => lightGoldTheme;

  // تم روشن — اینک مشکی؛ طلا فقط در دارک به‌عنوان اکسنت
  static ThemeData lightGoldTheme = ThemeData(
    brightness: Brightness.light,
    primaryColor: lightTextColor,
    scaffoldBackgroundColor: lightBackgroundColor,
    colorScheme: const ColorScheme.light(
      primary: lightTextColor,
      secondary: lightTextSecondary,
      surface: lightCardColor,
      onPrimary: Colors.white,
      onSecondary: Colors.white,
      onSurface: lightTextColor,
      surfaceContainerHighest: lightCardColor,
      onSurfaceVariant: lightTextSecondary,
    ),
    textTheme: ThemeData.light().textTheme.apply(
      bodyColor: lightTextColor,
      displayColor: lightTextColor,
      fontFamily: fontFamily,
    ),
    iconTheme: const IconThemeData(color: lightTextColor),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: lightTextColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.18),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: lightCardColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(color: lightTextColor.withValues(alpha: 0.2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: const BorderSide(color: lightDividerColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: const BorderSide(color: lightTextColor, width: 2),
      ),
      labelStyle: const TextStyle(color: lightTextSecondary),
      hintStyle: TextStyle(color: lightTextSecondary.withValues(alpha: 0.6)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: lightCardColor,
      contentTextStyle: const TextStyle(color: lightTextColor),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
        side: const BorderSide(color: lightDividerColor),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: lightBackgroundColor,
      foregroundColor: lightTextColor,
      elevation: 0,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      systemOverlayStyle: systemOverlayStyleFor(Brightness.light),
      titleTextStyle: TextStyle(
        color: lightTextColor,
        fontWeight: FontWeight.bold,
        fontSize: 18.sp,
      ),
      iconTheme: const IconThemeData(color: lightTextColor),
    ),
    cardTheme: CardThemeData(
      color: lightCardColor,
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.r),
        side: const BorderSide(color: lightDividerColor),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: lightCardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.r),
        side: const BorderSide(color: lightDividerColor, width: 1.5),
      ),
      titleTextStyle: TextStyle(
        color: lightTextColor,
        fontSize: 18.sp,
        fontWeight: FontWeight.bold,
      ),
      contentTextStyle: TextStyle(
        color: lightTextColor.withValues(alpha: 0.8),
        fontSize: 14.sp,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: lightDividerColor,
      thickness: 1,
      space: 1,
    ),
  );

  // ============================================
  // دکوریشن استاندارد پس‌زمینه صفحات (single source of truth)
  // بدون گرادیان — بک‌گراند تخت برای لایت و دارک
  // ============================================
  static BoxDecoration get lightPageDecoration =>
      const BoxDecoration(color: lightBackgroundColor);

  // تم تاریک
  static ThemeData darkGoldTheme = ThemeData(
    brightness: Brightness.dark,
    primaryColor: goldColor,
    scaffoldBackgroundColor: darkBackgroundColor,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFD4AF37), // طلایی اصلی
      secondary: Color(0xFFB8860B), // طلایی تیره
      surface: darkCardColor,
      onPrimary: Color(0xFF0A0A0A), // متن تیره روی طلایی
      onSecondary: Color(0xFFFFFFFF), // سفید روی طلایی تیره
      surfaceContainerHighest: darkSurfaceElevated,
      onSurfaceVariant: darkTextSecondary,
      error: errorColor,
      onError: Color(0xFF180505),
    ),
    textTheme: ThemeData.dark().textTheme.apply(
      bodyColor: darkTextColor,
      displayColor: darkTextColor,
      fontFamily: fontFamily,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: goldColor,
        foregroundColor: onGoldColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        elevation: 0,
        shadowColor: Colors.transparent,
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? onGoldColor
            : darkTextSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? goldColor
            : darkGreySeparator,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: darkCardColor,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(color: goldColor.withValues(alpha: 0.3)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: const BorderSide(color: darkGreySeparator),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: const BorderSide(color: goldColor, width: 2),
      ),
      labelStyle: TextStyle(color: goldColor.withValues(alpha: 0.8)),
      hintStyle: TextStyle(color: darkTextColor.withValues(alpha: 0.6)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: darkCardColor,
      contentTextStyle: const TextStyle(color: darkTextColor),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
        side: BorderSide(color: goldColor.withValues(alpha: 0.2)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: darkBackgroundColor,
      foregroundColor: darkTextColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      systemOverlayStyle: systemOverlayStyleFor(Brightness.dark),
      titleTextStyle: TextStyle(
        color: darkTextColor,
        fontWeight: FontWeight.bold,
        fontSize: 18.sp,
      ),
      iconTheme: const IconThemeData(color: darkTextColor),
    ),
    cardTheme: CardThemeData(
      color: darkCardColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: darkGreySeparator),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: darkCardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20.r),
        side: BorderSide(color: goldColor.withValues(alpha: 0.3), width: 1.5),
      ),
      titleTextStyle: TextStyle(
        color: goldColor,
        fontSize: 18.sp,
        fontWeight: FontWeight.bold,
      ),
      contentTextStyle: TextStyle(
        color: darkTextColor.withValues(alpha: 0.8),
        fontSize: 14.sp,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: darkGreySeparator,
      thickness: 1,
      space: 1,
    ),
  );
}

// ============================================
// Extension برای دسترسی آسان به رنگ‌های تم
// ============================================
extension AppThemeExtension on BuildContext {
  SystemUiOverlayStyle get systemOverlayStyle =>
      AppTheme.systemOverlayStyleFor(Theme.of(this).brightness);

  // رنگ‌های اصلی بر اساس تم
  Color get backgroundColor {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkBackgroundColor
        : AppTheme.lightBackgroundColor;
  }

  Color get cardColor {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkCardColor
        : AppTheme.lightCardColor;
  }

  Color get surfaceElevated {
    return isDark ? AppTheme.darkSurfaceElevated : AppTheme.lightCardColor;
  }

  Color get textColor {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkTextColor
        : AppTheme.lightTextColor;
  }

  Color get textSecondary {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkTextSecondary
        : AppTheme.lightTextSecondary;
  }

  Color get textDisabled {
    return isDark
        ? AppTheme.darkTextDisabled
        : AppTheme.lightTextSecondary.withValues(alpha: 0.55);
  }

  // رنگ‌های جداکننده بر اساس تم
  Color get separatorColor {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkGreySeparator
        : AppTheme.lightDividerColor;
  }

  // رنگ‌های gradient بر اساس تم
  Color get gradientStartColor {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkGreyGradient
        : AppTheme.lightGradientStart;
  }

  // رنگ پس‌زمینه خیلی تیره/روشن
  Color get veryDarkBackground {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.veryDarkBackground
        : AppTheme.lightCardColor;
  }

  // رنگ‌های دکمه بر اساس تم
  Color get buttonBackground {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkCardColor
        : AppTheme.lightCardColor;
  }

  Color get buttonText {
    final brightness = Theme.of(this).brightness;
    return brightness == Brightness.dark
        ? AppTheme.darkTextColor
        : AppTheme.lightTextColor;
  }

  // دکوریشن استاندارد پس‌زمینه صفحه (همه تب‌ها از این استفاده می‌کنند)
  BoxDecoration get pageDecoration => BoxDecoration(color: backgroundColor);

  // استایل یکپارچه هدرها
  Color get headerBackgroundColor => cardColor;

  Color get headerShadowColor {
    final isDark = Theme.of(this).brightness == Brightness.dark;
    return isDark
        ? Colors.black.withValues(alpha: 0.28)
        : textColor.withValues(alpha: 0.06);
  }

  BoxDecoration get headerContainerDecoration => BoxDecoration(
    color: headerBackgroundColor,
    border: Border(bottom: BorderSide(color: separatorColor)),
    boxShadow: [
      BoxShadow(
        color: headerShadowColor,
        blurRadius: 8.r,
        offset: Offset(0, 2.h),
      ),
    ],
  );

  TextStyle headerTitleStyle({
    double? fontSize,
    FontWeight fontWeight = FontWeight.bold,
  }) {
    return TextStyle(
      color: textColor,
      fontSize: fontSize ?? 20.sp,
      fontWeight: fontWeight,
      fontFamily: AppTheme.fontFamily,
    );
  }

  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Ink / selected chrome — طلایی در هر دو تم (لایت دیگر مشکی نیست).
  Color get inkAccent => AppTheme.goldColor;

  /// Filled action disc (play, primary CTA circle).
  Color get actionFill => AppTheme.goldColor;

  Color get actionOnFill => AppTheme.onGoldColor;

  // رنگ‌های gradient طلایی بر اساس تم
  List<Color> get goldGradientColors {
    return [AppTheme.darkGold, AppTheme.goldColor];
  }

  // رنگ‌های placeholder برای تصاویر
  Color get placeholderColor {
    return isDark ? AppTheme.grey300 : Colors.grey[200]!;
  }

  Color get placeholderIconColor {
    return isDark ? AppTheme.grey600 : Colors.grey[400]!;
  }

  /// عنوان استاندارد تم‌آگاه
  TextStyle get headingStyle =>
      AppTheme.headingStyle.copyWith(color: textColor);

  /// بدنهٔ ثانویه تم‌آگاه
  TextStyle get bodyStyle => AppTheme.bodyStyle.copyWith(color: textSecondary);

  TextStyle get dialogTitleStyle =>
      AppTheme.dialogTitleStyle.copyWith(color: textColor);

  TextStyle get dialogSubtitleStyle =>
      AppTheme.dialogSubtitleStyle.copyWith(color: textSecondary);

  TextStyle get dialogValueLabelStyle =>
      AppTheme.dialogValueLabelStyle.copyWith(color: textSecondary);

  TextStyle get dialogValueStyle =>
      AppTheme.dialogValueStyle.copyWith(color: textColor);

  TextStyle get dialogDescriptionStyle => AppTheme.dialogDescriptionStyle
      .copyWith(color: textColor.withValues(alpha: 0.85));

  TextStyle get dialogKeyPointStyle => AppTheme.dialogKeyPointStyle.copyWith(
    color: textColor.withValues(alpha: 0.9),
  );

  InputDecoration goldTextFieldDecoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(
        color: textSecondary,
        fontFamily: AppTheme.fontFamily,
      ),
      hintStyle: TextStyle(
        color: textSecondary.withValues(alpha: 0.7),
        fontFamily: AppTheme.fontFamily,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15.r),
        borderSide: BorderSide(
          color: isDark
              ? AppTheme.goldColor.withValues(alpha: 0.25)
              : separatorColor,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15.r),
        borderSide: BorderSide(color: isDark ? AppTheme.goldColor : textColor),
      ),
      filled: true,
      fillColor: cardColor,
      contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16),
    );
  }
}
