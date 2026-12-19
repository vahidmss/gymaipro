import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Snapshot of an in-progress workout session timer (total elapsed + rest countdown)
/// persisted locally so pressing Back or backgrounding the app never resets it.
class WorkoutActiveSessionSnapshot {
  const WorkoutActiveSessionSnapshot({
    required this.userId,
    required this.dateKey,
    this.programId,
    this.sessionId,
    this.sessionTitle = 'تمرین امروز',
    this.isFreeMode = false,
    this.hasLoggedSets = false,
    this.startedAtEpochMs,
    this.accumulatedSeconds = 0,
    this.isPaused = false,
    this.restEndTimeEpochMs,
    this.restTotalSeconds = 90,
    this.restPausedRemainingSeconds = 0,
    this.restRunning = false,
    this.restSessionActive = false,
    this.updatedAtEpochMs = 0,
  });

  factory WorkoutActiveSessionSnapshot.fromJson(Map<String, dynamic> json) {
    return WorkoutActiveSessionSnapshot(
      userId: (json['user_id'] as String?) ?? '',
      dateKey: (json['date_key'] as String?) ?? '',
      programId: json['program_id'] as String?,
      sessionId: json['session_id'] as String?,
      sessionTitle: (json['session_title'] as String?) ?? 'تمرین امروز',
      isFreeMode: json['is_free_mode'] == true,
      hasLoggedSets: json['has_logged_sets'] == true,
      startedAtEpochMs: (json['started_at_epoch_ms'] as num?)?.toInt(),
      accumulatedSeconds:
          ((json['accumulated_seconds'] as num?)?.toInt() ?? 0).clamp(0, 86400),
      isPaused: json['is_paused'] == true,
      restEndTimeEpochMs: (json['rest_end_time_epoch_ms'] as num?)?.toInt(),
      restTotalSeconds:
          ((json['rest_total_seconds'] as num?)?.toInt() ?? 90).clamp(1, 3600),
      restPausedRemainingSeconds:
          ((json['rest_paused_remaining_seconds'] as num?)?.toInt() ?? 0)
              .clamp(0, 3600),
      restRunning: json['rest_running'] == true,
      restSessionActive: json['rest_session_active'] == true,
      updatedAtEpochMs: (json['updated_at_epoch_ms'] as num?)?.toInt() ?? 0,
    );
  }

  final String userId;
  final String dateKey;
  final String? programId;
  final String? sessionId;
  final String sessionTitle;
  final bool isFreeMode;
  final bool hasLoggedSets;

  final int? startedAtEpochMs;
  final int accumulatedSeconds;
  final bool isPaused;

  final int? restEndTimeEpochMs;
  final int restTotalSeconds;
  final int restPausedRemainingSeconds;
  final bool restRunning;
  final bool restSessionActive;

  final int updatedAtEpochMs;

  /// Compute current total elapsed seconds using wall clock.
  int computeElapsedSeconds([DateTime? now]) {
    final currentMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (isPaused || startedAtEpochMs == null) {
      return accumulatedSeconds.clamp(0, 86400);
    }
    final delta = (currentMs - startedAtEpochMs!) ~/ 1000;
    return (accumulatedSeconds + (delta > 0 ? delta : 0)).clamp(0, 86400);
  }

  /// Compute remaining rest seconds (0 when expired or inactive).
  int computeRestRemainingSeconds([DateTime? now]) {
    if (!restSessionActive) return 0;
    if (!restRunning) return restPausedRemainingSeconds.clamp(0, 3600);
    if (restEndTimeEpochMs == null) return 0;
    final msLeft =
        restEndTimeEpochMs! - (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (msLeft <= 0) return 0;
    return (msLeft / 1000).ceil().clamp(0, 3600);
  }

  bool isExpired([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final anchorMs = updatedAtEpochMs > 0
        ? updatedAtEpochMs
        : (startedAtEpochMs ?? 0);
    if (anchorMs <= 0) return true;
    final ageMs = ref.millisecondsSinceEpoch - anchorMs;
    if (ageMs < -const Duration(minutes: 5).inMilliseconds) return true;
    return ageMs > const Duration(hours: 6).inMilliseconds;
  }

  WorkoutActiveSessionSnapshot copyWith({
    String? userId,
    String? dateKey,
    String? programId,
    String? sessionId,
    String? sessionTitle,
    bool? isFreeMode,
    bool? hasLoggedSets,
    int? startedAtEpochMs,
    bool clearStartedAt = false,
    int? accumulatedSeconds,
    bool? isPaused,
    int? restEndTimeEpochMs,
    bool clearRestEndTime = false,
    int? restTotalSeconds,
    int? restPausedRemainingSeconds,
    bool? restRunning,
    bool? restSessionActive,
    int? updatedAtEpochMs,
  }) {
    return WorkoutActiveSessionSnapshot(
      userId: userId ?? this.userId,
      dateKey: dateKey ?? this.dateKey,
      programId: programId ?? this.programId,
      sessionId: sessionId ?? this.sessionId,
      sessionTitle: sessionTitle ?? this.sessionTitle,
      isFreeMode: isFreeMode ?? this.isFreeMode,
      hasLoggedSets: hasLoggedSets ?? this.hasLoggedSets,
      startedAtEpochMs: clearStartedAt
          ? null
          : (startedAtEpochMs ?? this.startedAtEpochMs),
      accumulatedSeconds: accumulatedSeconds ?? this.accumulatedSeconds,
      isPaused: isPaused ?? this.isPaused,
      restEndTimeEpochMs: clearRestEndTime
          ? null
          : (restEndTimeEpochMs ?? this.restEndTimeEpochMs),
      restTotalSeconds: restTotalSeconds ?? this.restTotalSeconds,
      restPausedRemainingSeconds:
          restPausedRemainingSeconds ?? this.restPausedRemainingSeconds,
      restRunning: restRunning ?? this.restRunning,
      restSessionActive: restSessionActive ?? this.restSessionActive,
      updatedAtEpochMs: updatedAtEpochMs ?? this.updatedAtEpochMs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'user_id': userId,
      'date_key': dateKey,
      if (programId != null) 'program_id': programId,
      if (sessionId != null) 'session_id': sessionId,
      'session_title': sessionTitle,
      'is_free_mode': isFreeMode,
      'has_logged_sets': hasLoggedSets,
      if (startedAtEpochMs != null) 'started_at_epoch_ms': startedAtEpochMs,
      'accumulated_seconds': accumulatedSeconds,
      'is_paused': isPaused,
      if (restEndTimeEpochMs != null)
        'rest_end_time_epoch_ms': restEndTimeEpochMs,
      'rest_total_seconds': restTotalSeconds,
      'rest_paused_remaining_seconds': restPausedRemainingSeconds,
      'rest_running': restRunning,
      'rest_session_active': restSessionActive,
      'updated_at_epoch_ms': updatedAtEpochMs,
    };
  }
}

/// Persistent local store for active workout log timers.
class WorkoutActiveSessionStore {
  WorkoutActiveSessionStore._();

  static final WorkoutActiveSessionStore instance =
      WorkoutActiveSessionStore._();

  /// Incremented on every save/clear so Dashboard hero widgets refresh live.
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static String dateKeyOf(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _storageKey(String userId) =>
      'workout_active_session_v1_$userId';

  Future<WorkoutActiveSessionSnapshot?> load(
    String userId, {
    String? expectedDateKey,
    DateTime? now,
  }) async {
    if (userId.trim().isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey(userId));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final snap = WorkoutActiveSessionSnapshot.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      if (snap.isExpired(now)) {
        await clear(userId);
        return null;
      }
      if (expectedDateKey != null && snap.dateKey != expectedDateKey) {
        return null;
      }
      return snap;
    } catch (_) {
      return null;
    }
  }

  Future<void> save(
    WorkoutActiveSessionSnapshot snapshot, {
    DateTime? now,
  }) async {
    if (snapshot.userId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final stamped = snapshot.copyWith(
        updatedAtEpochMs: (now ?? DateTime.now()).millisecondsSinceEpoch,
      );
      await prefs.setString(
        _storageKey(snapshot.userId),
        jsonEncode(stamped.toJson()),
      );
      version.value++;
    } catch (_) {}
  }

  Future<WorkoutActiveSessionSnapshot> startOrResume({
    required String userId,
    required String dateKey,
    String? programId,
    String? sessionId,
    String sessionTitle = 'تمرین امروز',
    bool isFreeMode = false,
    bool hasLoggedSets = false,
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final existing = await load(userId, expectedDateKey: dateKey, now: ref);
    if (existing != null) {
      final updated = existing.copyWith(
        programId: programId ?? existing.programId,
        sessionId: sessionId ?? existing.sessionId,
        sessionTitle: sessionTitle.trim().isNotEmpty
            ? sessionTitle.trim()
            : existing.sessionTitle,
        isFreeMode: isFreeMode || existing.isFreeMode,
        hasLoggedSets: hasLoggedSets || existing.hasLoggedSets,
      );
      await save(updated, now: ref);
      return updated;
    }

    final created = WorkoutActiveSessionSnapshot(
      userId: userId,
      dateKey: dateKey,
      programId: programId,
      sessionId: sessionId,
      sessionTitle: sessionTitle.trim().isNotEmpty
          ? sessionTitle.trim()
          : 'تمرین امروز',
      isFreeMode: isFreeMode,
      hasLoggedSets: hasLoggedSets,
      startedAtEpochMs: ref.millisecondsSinceEpoch,
      accumulatedSeconds: 0,
      isPaused: false,
      updatedAtEpochMs: ref.millisecondsSinceEpoch,
    );
    await save(created, now: ref);
    return created;
  }

  Future<WorkoutActiveSessionSnapshot?> markSetLogged(
    String userId, {
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final existing = await load(userId, now: ref);
    if (existing == null) return null;
    if (existing.hasLoggedSets) return existing;
    final updated = existing.copyWith(hasLoggedSets: true);
    await save(updated, now: ref);
    return updated;
  }

  Future<WorkoutActiveSessionSnapshot?> pauseTimer(
    String userId, {
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final existing = await load(userId, now: ref);
    if (existing == null) return null;
    if (existing.isPaused) return existing;
    final elapsed = existing.computeElapsedSeconds(ref);
    final updated = existing.copyWith(
      accumulatedSeconds: elapsed,
      clearStartedAt: true,
      isPaused: true,
    );
    await save(updated, now: ref);
    return updated;
  }

  Future<WorkoutActiveSessionSnapshot?> resumeTimer(
    String userId, {
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final existing = await load(userId, now: ref);
    if (existing == null) return null;
    if (!existing.isPaused && existing.startedAtEpochMs != null) {
      return existing;
    }
    final updated = existing.copyWith(
      startedAtEpochMs: ref.millisecondsSinceEpoch,
      isPaused: false,
    );
    await save(updated, now: ref);
    return updated;
  }

  Future<WorkoutActiveSessionSnapshot?> resetTimer(
    String userId, {
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final existing = await load(userId, now: ref);
    if (existing == null) return null;
    final updated = existing.copyWith(
      accumulatedSeconds: 0,
      startedAtEpochMs: ref.millisecondsSinceEpoch,
      isPaused: false,
    );
    await save(updated, now: ref);
    return updated;
  }

  Future<void> updateRestState({
    required String userId,
    required bool restSessionActive,
    required bool restRunning,
    required int restTotalSeconds,
    required int restPausedRemainingSeconds,
    DateTime? restEndTime,
    DateTime? now,
  }) async {
    final ref = now ?? DateTime.now();
    final existing = await load(userId, now: ref);
    if (existing == null) return;
    final updated = existing.copyWith(
      restSessionActive: restSessionActive,
      restRunning: restRunning,
      restTotalSeconds: restTotalSeconds.clamp(1, 3600),
      restPausedRemainingSeconds: restPausedRemainingSeconds.clamp(0, 3600),
      restEndTimeEpochMs: restEndTime?.millisecondsSinceEpoch,
      clearRestEndTime: restEndTime == null,
    );
    await save(updated, now: ref);
  }

  Future<void> clear(String userId) async {
    if (userId.trim().isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_storageKey(userId));
      version.value++;
    } catch (_) {}
  }
}
