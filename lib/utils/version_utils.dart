/// Semantic version helpers used for remote update checks.
class VersionUtils {
  VersionUtils._();

  /// Returns negative if [current] < [target], zero if equal, positive if greater.
  static int compare(String current, String target) {
    final currentParts = _parseParts(current);
    final targetParts = _parseParts(target);
    final maxLength = currentParts.length > targetParts.length
        ? currentParts.length
        : targetParts.length;

    for (var i = 0; i < maxLength; i++) {
      final c = i < currentParts.length ? currentParts[i] : 0;
      final t = i < targetParts.length ? targetParts[i] : 0;
      if (c < t) return -1;
      if (c > t) return 1;
    }
    return 0;
  }

  static bool isLessThan(String current, String target) =>
      compare(current, target) < 0;

  static bool isGreaterThan(String current, String target) =>
      compare(current, target) > 0;

  static final RegExp _validVersionPattern = RegExp(r'^\d+(\.\d+){1,2}$');

  /// Converts Persian (`۰-۹`) and Arabic-Indic (`٠-٩`) digits to ASCII `0-9`.
  static String normalizeDigits(String input) {
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final codeUnit in input.codeUnits) {
      final char = String.fromCharCode(codeUnit);
      final pIdx = persian.indexOf(char);
      if (pIdx >= 0) {
        buffer.write(pIdx);
        continue;
      }
      final aIdx = arabic.indexOf(char);
      if (aIdx >= 0) {
        buffer.write(aIdx);
        continue;
      }
      buffer.write(char);
    }
    return buffer.toString();
  }

  static bool isValidVersion(String raw) {
    final normalized = normalizeDigits(raw).trim();
    return _validVersionPattern.hasMatch(normalized);
  }

  static List<int> _parseParts(String raw) {
    final normalized = normalizeDigits(raw)
        .trim()
        .split('+')
        .first
        .split('-')
        .first;
    return normalized
        .split('.')
        .map((part) => int.tryParse(part.trim()) ?? 0)
        .toList();
  }
}
