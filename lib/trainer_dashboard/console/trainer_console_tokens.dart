import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// Semantic tones inspired by Niventa's "Quiet Chrome, High Density" console,
/// adapted natively to Gymaipro's Dark & Light Gold visual identity.
enum TrainerTone {
  brand,
  success,
  warning,
  danger,
  info,
  violet,
  neutral,
}

class TrainerToneColors {
  const TrainerToneColors({
    required this.fg,
    required this.bg,
    required this.border,
  });

  final Color fg;
  final Color bg;
  final Color border;
}

class TrainerConsolePalette {
  const TrainerConsolePalette({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.chrome,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accent,
    required this.accentSoft,
    required this.accentBorder,
    required this.onAccent,
  });

  factory TrainerConsolePalette.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) {
      return TrainerConsolePalette(
        isDark: true,
        bg: const Color(0xFF0D0E10),
        surface: const Color(0xFF15171A),
        surfaceElevated: const Color(0xFF1C1F24),
        chrome: const Color(0xFF111316),
        border: const Color(0xFF262A30),
        borderSubtle: const Color(0xFF1D2026),
        textPrimary: const Color(0xFFF5F6F8),
        textSecondary: const Color(0xFFA6AEBC),
        textTertiary: const Color(0xFF7B8494),
        accent: AppTheme.goldColor,
        accentSoft: AppTheme.goldColor.withValues(alpha: 0.14),
        accentBorder: AppTheme.goldColor.withValues(alpha: 0.34),
        onAccent: const Color(0xFF12100A),
      );
    }
    return TrainerConsolePalette(
      isDark: false,
      bg: const Color(0xFFF6F7F9),
      surface: const Color(0xFFFFFFFF),
      surfaceElevated: const Color(0xFFFAFBFD),
      chrome: const Color(0xFFFCFCFD),
      border: const Color(0xFFE4E7EC),
      borderSubtle: const Color(0xFFEFF1F4),
      textPrimary: const Color(0xFF101828),
      textSecondary: const Color(0xFF475467),
      textTertiary: const Color(0xFF667085),
      accent: const Color(0xFFA97B18),
      accentSoft: const Color(0xFFFDF6E3),
      accentBorder: const Color(0xFFEBD18D),
      onAccent: const Color(0xFFFFFFFF),
    );
  }

  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color chrome;
  final Color border;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accent;
  final Color accentSoft;
  final Color accentBorder;
  final Color onAccent;

  TrainerToneColors tone(TrainerTone t) {
    if (isDark) {
      return switch (t) {
        TrainerTone.brand => TrainerToneColors(
            fg: AppTheme.goldColor,
            bg: AppTheme.goldColor.withValues(alpha: 0.13),
            border: AppTheme.goldColor.withValues(alpha: 0.32),
          ),
        TrainerTone.success => const TrainerToneColors(
            fg: Color(0xFF34D399),
            bg: Color(0xFF112A22),
            border: Color(0xFF1E4F3E),
          ),
        TrainerTone.warning => const TrainerToneColors(
            fg: Color(0xFFFBBF24),
            bg: Color(0xFF2D220E),
            border: Color(0xFF564018),
          ),
        TrainerTone.danger => const TrainerToneColors(
            fg: Color(0xFFF87171),
            bg: Color(0xFF2E1517),
            border: Color(0xFF5D272A),
          ),
        TrainerTone.info => const TrainerToneColors(
            fg: Color(0xFF60A5FA),
            bg: Color(0xFF132238),
            border: Color(0xFF223E66),
          ),
        TrainerTone.violet => const TrainerToneColors(
            fg: Color(0xFFA78BFA),
            bg: Color(0xFF201836),
            border: Color(0xFF3E2D69),
          ),
        TrainerTone.neutral => TrainerToneColors(
            fg: textSecondary,
            bg: surfaceElevated,
            border: border,
          ),
      };
    }

    return switch (t) {
      TrainerTone.brand => TrainerToneColors(
          fg: accent,
          bg: accentSoft,
          border: accentBorder,
        ),
      TrainerTone.success => const TrainerToneColors(
          fg: Color(0xFF047857),
          bg: Color(0xFFE7F6F0),
          border: Color(0xFFABEFC6),
        ),
      TrainerTone.warning => const TrainerToneColors(
          fg: Color(0xFFB45309),
          bg: Color(0xFFFEF6E7),
          border: Color(0xFFFBD9A5),
        ),
      TrainerTone.danger => const TrainerToneColors(
          fg: Color(0xFFB91C1C),
          bg: Color(0xFFFEF3F2),
          border: Color(0xFFFECDCA),
        ),
      TrainerTone.info => const TrainerToneColors(
          fg: Color(0xFF175CD3),
          bg: Color(0xFFEFF8FF),
          border: Color(0xFFB2DDFF),
        ),
      TrainerTone.violet => const TrainerToneColors(
          fg: Color(0xFF6D28D9),
          bg: Color(0xFFF5F3FF),
          border: Color(0xFFDDD6FE),
        ),
      TrainerTone.neutral => TrainerToneColors(
          fg: textSecondary,
          bg: const Color(0xFFF2F4F7),
          border: border,
        ),
    };
  }
}

abstract final class TrainerConsoleSpacing {
  static const double xs = 6;
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 18;
  static const double xl = 24;
}

abstract final class TrainerConsoleRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
}

abstract final class TrainerConsoleFormat {
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static String toPersianDigits(String input) {
    const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(en[i], fa[i]);
    }
    return out;
  }

  static String count(num value) {
    final s = value.toInt().toString();
    final buf = StringBuffer();
    final len = s.length;
    for (var i = 0; i < len; i++) {
      final rev = len - i;
      buf.write(s[i]);
      if (rev > 1 && rev % 3 == 1 && s[i] != '-') buf.write('٬');
    }
    return toPersianDigits(buf.toString());
  }

  static String tomanFromRial(int rial, {bool withUnit = true}) {
    final toman = (rial / 10).round();
    final formatted = count(toman);
    return withUnit ? '$formatted تومان' : formatted;
  }

  static String toman(int toman, {bool withUnit = true}) {
    final formatted = count(toman);
    return withUnit ? '$formatted تومان' : formatted;
  }

  static String jalaliDate(DateTime? dt) {
    if (dt == null) return '—';
    final j = Jalali.fromDateTime(dt.toLocal());
    final m = j.month.toString().padLeft(2, '0');
    final d = j.day.toString().padLeft(2, '0');
    return toPersianDigits('${j.year}/$m/$d');
  }

  static String todayJalaliFull() {
    final j = Jalali.fromDateTime(DateTime.now());
    const months = [
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'تیر',
      'مرداد',
      'شهریور',
      'مهر',
      'آبان',
      'آذر',
      'دی',
      'بهمن',
      'اسفند',
    ];
    return toPersianDigits('${j.day} ${months[j.month - 1]} ${j.year}');
  }

  static String relativeTime(DateTime? dt) {
    if (dt == null) return '—';
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inMinutes < 1) return 'هم‌اکنون';
    if (diff.inMinutes < 60) return '${toPersianDigits('${diff.inMinutes}')} دقیقه پیش';
    if (diff.inHours < 24) return '${toPersianDigits('${diff.inHours}')} ساعت پیش';
    if (diff.inDays < 7) return '${toPersianDigits('${diff.inDays}')} روز پیش';
    return jalaliDate(dt);
  }

  static String serviceLabel(String? serviceType) {
    return switch (serviceType) {
      'training' => 'برنامه تمرینی',
      'diet' => 'برنامه غذایی',
      'consulting' => 'مشاوره و همراهی',
      'package' => 'پکیج کامل',
      _ => serviceType ?? 'خدمت',
    };
  }

  static String goalLabel(String? goal) {
    return switch (goal) {
      'weight_loss' => 'کاهش وزن',
      'muscle_gain' => 'افزایش حجم',
      'strength' => 'قدرت بدنی',
      'endurance' => 'استقامت',
      'general_fitness' => 'تناسب اندام',
      _ => (goal == null || goal.isEmpty) ? 'تعیین نشده' : goal,
    };
  }

  static String noteCategoryLabel(String category) {
    return switch (category) {
      'injury' => 'آسیب / محدودیت',
      'goal' => 'هدف‌گذاری',
      'nutrition' => 'تغذیه',
      'milestone' => 'دستاورد',
      'reminder' => 'یادآوری',
      _ => 'یادداشت عمومی',
    };
  }

  static TrainerTone noteCategoryTone(String category) {
    return switch (category) {
      'injury' => TrainerTone.danger,
      'goal' => TrainerTone.brand,
      'nutrition' => TrainerTone.success,
      'milestone' => TrainerTone.violet,
      'reminder' => TrainerTone.warning,
      _ => TrainerTone.neutral,
    };
  }
}
