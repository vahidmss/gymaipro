import 'package:shared_preferences/shared_preferences.dart';

/// Marks a workout session as explicitly finished for recovery / coach home.
abstract final class SessionAnalysisCompletionSignals {
  static Future<void> markCompleted({
    required String userId,
    required int completedSets,
    SharedPreferences? preferences,
  }) async {
    if (userId.isEmpty) return;
    final prefs = preferences ?? await SharedPreferences.getInstance();
    final now = DateTime.now();
    final fatigue = (completedSets * 2).clamp(0, 40);
    var baseline =
        int.tryParse(prefs.getString('recovery_score_$userId') ?? '') ?? 70;
    final rawPrevAt = prefs.getString('last_workout_completed_at_$userId');
    final prevAt = DateTime.tryParse(rawPrevAt ?? '');
    if (prevAt != null) {
      final restDays = now
          .difference(DateTime(prevAt.year, prevAt.month, prevAt.day))
          .inDays;
      if (restDays > 0) {
        baseline = (baseline + restDays * 10).clamp(baseline, 100);
      }
    }
    final next = (baseline - fatigue).clamp(15, 100);
    await prefs.setString('recovery_score_$userId', '$next');
    await prefs.setString(
      'last_workout_completed_at_$userId',
      now.toIso8601String(),
    );
  }
}
