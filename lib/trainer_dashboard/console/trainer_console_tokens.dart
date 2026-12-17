import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// Semantic tones for the trainer/admin consoles, backed by [GymTokens].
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
  const new({
    required this.fg,
    required this.bg,
    required this.border,
  });

  final Color fg;
  final Color bg;
  final Color border;
}

class TrainerConsolePalette {
  const new({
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
    this.tokens,
  });

  factory of(BuildContext context) {
    final t = GymTokens.of(context);
    return TrainerConsolePalette(
      isDark: t.isDark,
      bg: t.bg,
      surface: t.surface,
      surfaceElevated: t.surfaceElevated,
      chrome: t.chrome,
      border: t.border,
      borderSubtle: t.borderSubtle,
      textPrimary: t.textPrimary,
      textSecondary: t.textSecondary,
      textTertiary: t.textTertiary,
      accent: t.accentFill,
      accentSoft: t.accentSoft,
      accentBorder: t.accentBorder,
      onAccent: t.onAccent,
      tokens: t,
    );
  }

  final GymTokens? tokens;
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
    final g = tokens ?? (isDark ? GymTokens.dark : GymTokens.light);
    final resolved = switch (t) {
      TrainerTone.brand => g.brand,
      TrainerTone.success => g.success,
      TrainerTone.warning => g.warning,
      TrainerTone.danger => g.danger,
      TrainerTone.info => g.info,
      TrainerTone.violet => g.violet,
      TrainerTone.neutral => g.neutral,
    };
    return TrainerToneColors(
      fg: resolved.fg,
      bg: resolved.bg,
      border: resolved.border,
    );
  }
}

abstract final class TrainerConsoleRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
}

abstract final class TrainerConsoleFormat {
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static String toPersianDigits(String input) {
    const en = <String>['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
    const fa = <String>['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
    var out = input;
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(en[i], fa[i]);
    }
    return out;
  }

  static String digits(Object value) => toPersianDigits(value.toString());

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
    if (dt == null) return '-';
    final j = Jalali.fromDateTime(dt.toLocal());
    final m = j.month.toString().padLeft(2, '0');
    final d = j.day.toString().padLeft(2, '0');
    return toPersianDigits('${j.year}/$m/$d');
  }

  static String todayJalaliFull() {
    final j = Jalali.fromDateTime(DateTime.now());
    const months = <String>[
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
    if (dt == null) return '-';
    final diff = DateTime.now().difference(dt.toLocal());
    if (diff.inMinutes < 1) return 'هم‌اکنون';
    if (diff.inMinutes < 60) {
      return '${toPersianDigits('${diff.inMinutes}')} دقیقه پیش';
    }
    if (diff.inHours < 24) {
      return '${toPersianDigits('${diff.inHours}')} ساعت پیش';
    }
    if (diff.inDays < 7) {
      return '${toPersianDigits('${diff.inDays}')} روز پیش';
    }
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
