import 'package:gymaipro/models/muscle_targets.dart';

/// گروه عضلانی درشت از روی قوی‌ترین کلید هیت‌مپ.
String? mainMuscleGroupFromTargets(Map<String, int> targets) {
  final sorted = MuscleTargets.sortedEntries(targets);
  if (sorted.isEmpty) return null;
  return _groupForKey(sorted.first.key);
}

/// متن عضلات فرعی از روی کلیدهای غیر اصلی.
String secondaryMusclesTextFromTargets(Map<String, int> targets) {
  final sorted = MuscleTargets.sortedEntries(targets);
  if (sorted.length <= 1) return '';
  return sorted.skip(1).map((e) => MuscleTargets.label(e.key)).join('، ');
}

String? _groupForKey(String key) {
  const map = <String, String>{
    'chest_upper': 'سینه',
    'chest_middle': 'سینه',
    'chest_lower': 'سینه',
    'shoulder_anterior': 'شانه',
    'shoulder_lateral': 'شانه',
    'shoulder_posterior': 'شانه',
    'triceps': 'بازو',
    'biceps': 'بازو',
    'forearms': 'ساعد',
    'back_lat': 'پشت',
    'back_trap': 'پشت',
    'lower_back': 'پشت',
    'quads': 'پا',
    'hamstrings': 'پا',
    'glutes': 'سرینی',
    'calf': 'پا',
    'abs': 'شکم',
  };
  return map[key];
}
