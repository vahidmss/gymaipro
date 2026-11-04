/// Normalize the three digit sets commonly entered by Persian keyboards.
String toLatinDigits(String value) => String.fromCharCodes(
  value.runes.map((rune) {
    if (rune >= 0x06f0 && rune <= 0x06f9) return rune - 0x06f0 + 0x30;
    if (rune >= 0x0660 && rune <= 0x0669) return rune - 0x0660 + 0x30;
    return rune;
  }),
);

/// A whole toman amount. Decimal and negative amounts must not be reinterpreted.
int? parseTomanAmount(String input) {
  final digits = toLatinDigits(input)
      .replaceAll(RegExp(r'[,٬\s\u200e\u200f]'), '');
  if (!RegExp(r'^[0-9]+$').hasMatch(digits)) return null;
  return int.tryParse(digits);
}
