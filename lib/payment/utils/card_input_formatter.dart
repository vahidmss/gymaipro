import 'package:flutter/services.dart';

/// فرمت کننده شماره کارت با فاصله خودکار (با پشتیبانی از ارقام فارسی/عربی و Paste)
class CardNumberInputFormatter extends TextInputFormatter {
  static String _extractAsciiDigits(String raw) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final code in raw.runes) {
      final ch = String.fromCharCode(code);
      final fi = fa.indexOf(ch);
      if (fi >= 0) {
        buf.write(fi);
      } else {
        final ai = ar.indexOf(ch);
        if (ai >= 0) {
          buf.write(ai);
        } else if (code >= 48 && code <= 57) {
          buf.write(ch);
        }
      }
      if (buf.length >= 16) break;
    }
    return buf.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = _extractAsciiDigits(newValue.text);

    if (text.isEmpty) {
      return newValue.copyWith(
        text: '',
        selection: const TextSelection.collapsed(offset: 0),
      );
    }

    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && i % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(text[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

