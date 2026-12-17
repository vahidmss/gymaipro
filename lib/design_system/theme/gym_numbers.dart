/// Persian numeric and unit formatting helpers.
abstract final class GymNumbers {
  static const List<String> _enDigits = <String>[
    '0',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
  ];

  static const List<String> _faDigits = <String>[
    '۰',
    '۱',
    '۲',
    '۳',
    '۴',
    '۵',
    '۶',
    '۷',
    '۸',
    '۹',
  ];

  /// Converts ASCII digits (`0-9`) in [value] to Persian digits (`۰-۹`).
  static String digits(Object value) {
    var out = value.toString();
    for (var i = 0; i < 10; i++) {
      out = out.replaceAll(_enDigits[i], _faDigits[i]);
    }
    return out;
  }

  /// Formats an integer with Persian thousands separators (`٬`).
  static String integer(num value) {
    final rounded = value.round();
    final isNegative = rounded < 0;
    final raw = rounded.abs().toString();
    final buf = StringBuffer();
    if (isNegative) buf.write('-');
    final len = raw.length;
    for (var i = 0; i < len; i++) {
      final rev = len - i;
      buf.write(raw[i]);
      if (rev > 1 && rev % 3 == 1) buf.write('٬');
    }
    return digits(buf.toString());
  }

  /// Formats a decimal number using Persian decimal separator (`٫`).
  static String decimal(
    num value, {
    int fractionDigits = 1,
    bool trimTrailingZeros = true,
  }) {
    if (fractionDigits <= 0) return integer(value);
    final isNegative = value < 0;
    final fixed = value.abs().toStringAsFixed(fractionDigits);
    final parts = fixed.split('.');
    final intPart = integer(int.parse(parts[0]));
    var fracPart = parts.length > 1 ? parts[1] : '';
    if (trimTrailingZeros) {
      fracPart = fracPart.replaceFirst(RegExp(r'0+$'), '');
    }
    final sign = isNegative && (intPart != '۰' || fracPart.isNotEmpty)
        ? '-'
        : '';
    if (fracPart.isEmpty) return '$sign$intPart';
    return '$sign$intPart٫${digits(fracPart)}';
  }

  /// Formats a percentage value (e.g. `82` -> `'۸۲٪'`).
  /// Set [isFraction] to `true` when [value] is in `0..1` range.
  static String percent(
    num value, {
    int fractionDigits = 0,
    bool isFraction = false,
  }) {
    final scaled = isFraction ? value * 100 : value;
    final numText = fractionDigits > 0
        ? decimal(scaled, fractionDigits: fractionDigits)
        : integer(scaled);
    return '$numText٪';
  }

  /// Formats a ratio pair such as `'۳ / ۴'`.
  static String ratio(
    num current,
    num total, {
    String separator = ' / ',
  }) {
    return '${integer(current)}$separator${integer(total)}';
  }

  /// Formats [duration] as `mm:ss` (or `hh:mm:ss` when >= 1 hour) in Persian digits.
  static String timer(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      final hh = hours.toString().padLeft(2, '0');
      return digits('$hh:$minutes:$seconds');
    }
    return digits('$minutes:$seconds');
  }

  /// Formats a Toman currency amount with Persian thousands separators.
  static String toman(num amount, {bool withUnit = true}) {
    final formatted = integer(amount);
    return withUnit ? '$formatted تومان' : formatted;
  }

  /// Converts Rial to Toman and formats it with Persian thousands separators.
  static String tomanFromRial(num rial, {bool withUnit = true}) {
    return toman((rial / 10).round(), withUnit: withUnit);
  }

  /// Formats body/load weight in kilograms.
  static String kg(
    num value, {
    int fractionDigits = 1,
    bool withUnit = true,
  }) {
    final formatted = decimal(value, fractionDigits: fractionDigits);
    return withUnit ? '$formatted کیلوگرم' : formatted;
  }

  /// Formats nutrition mass in grams.
  static String grams(
    num value, {
    int fractionDigits = 0,
    bool withUnit = true,
  }) {
    final formatted = fractionDigits > 0
        ? decimal(value, fractionDigits: fractionDigits)
        : integer(value);
    return withUnit ? '$formatted گرم' : formatted;
  }

  /// Formats energy in kilocalories.
  static String kcal(num value, {bool withUnit = true}) {
    final formatted = integer(value);
    return withUnit ? '$formatted کالری' : formatted;
  }

  /// Formats fluid volume in milliliters.
  static String ml(num value, {bool withUnit = true}) {
    final formatted = integer(value);
    return withUnit ? '$formatted میلی‌لیتر' : formatted;
  }
}
