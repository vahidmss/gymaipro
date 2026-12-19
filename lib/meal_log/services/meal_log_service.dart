import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:gymaipro/achievements/achievement_hooks.dart';
import 'package:gymaipro/meal_log/models/food_log.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/ranking/services/ranking_service.dart';
import 'package:gymaipro/ranking/services/ranking_tracker_helper.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/food_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gymaipro/core/backend_client.dart';

class MealLogService {
  MealLogService();

  final String _tableName = 'food_logs';
  String? _cachedProfileUserId;

  void clearProfileIdCache() {
    _cachedProfileUserId = null;
  }

  static Timer? _rankingScoreDebounceTimer;
  static String? _pendingRankingUserId;
  static const Duration _rankingScoreDebounce = Duration(seconds: 25);

  bool _logHasFoodEntries(FoodLog log) {
    return log.meals.any((meal) => meal.foods.isNotEmpty) ||
        log.supplements.any((s) => s.followedPlan);
  }

  void _scheduleRankingSideEffects(String userId) {
    unawaited(_trackMealActivity(userId));
    unawaited(AchievementHooks.unlockOnce('log_diet'));
    unawaited(AchievementHooks.unlockOnce('log_calorie'));
    _scheduleDebouncedRankingScoreUpdate(userId);
  }

  Future<void> _trackMealActivity(String userId) async {
    try {
      await RankingTrackerHelper().trackMealLog(userId: userId);
    } catch (_) {}
  }

  void _scheduleDebouncedRankingScoreUpdate(String userId) {
    _pendingRankingUserId = userId;
    _rankingScoreDebounceTimer?.cancel();
    _rankingScoreDebounceTimer = Timer(_rankingScoreDebounce, () {
      final pendingUserId = _pendingRankingUserId;
      if (pendingUserId == null) return;
      unawaited(
        RankingService()
            .updateCurrentUserRanking(userId: pendingUserId)
            .catchError((_) {}),
      );
    });
  }

  /// در این پروژه food_logs.user_id به profiles.id اشاره دارد (نه auth.users.id)
  Future<String?> _getCurrentUserId() async {
    if (_cachedProfileUserId != null && _cachedProfileUserId!.isNotEmpty) {
      return _cachedProfileUserId;
    }

    final cachedProfileId = SimpleProfileService.cachedProfileId;
    if (cachedProfileId != null) {
      _cachedProfileUserId = cachedProfileId;
      return cachedProfileId;
    }

    final profile = await SimpleProfileService.getCurrentProfile();
    if (profile != null) {
      final id = profile['id'] as String?;
      if (id != null && id.isNotEmpty) {
        _cachedProfileUserId = id;
        return id;
      }
    }

    final authId = GymBackend.instance.client.auth.currentUser?.id;
    if (authId != null && authId.isNotEmpty) {
      _cachedProfileUserId = authId;
    }
    return authId;
  }

  /// Get food log for a specific date
  Future<FoodLog?> getLogForDate(DateTime date) async {
    try {
      final client = GymBackend.instance.client;
      final userId = await _getCurrentUserId();
      if (userId == null) throw Exception('User not authenticated');

      final dateString = date.toIso8601String().substring(0, 10);

      final localCached = await loadLogLocal(date);
      final localDirty = await _isDirty(date);

      // If offline or local has unsynced edits, protect local work first
      final isOnline = await ConnectivityService.instance.checkNow();
      if (!isOnline) {
        return localCached;
      }
      if (localDirty && localCached != null) {
        unawaited(saveLog(localCached, trackRanking: false).catchError((_) {}));
        return localCached;
      }

      // Get log for specific date
      final response = await client
          .from(_tableName)
          .select()
          .eq('user_id', userId)
          .eq('log_date', dateString)
          .maybeSingle();

      if (response != null) {
        final remoteLog = FoodLog.fromJson(response);
        await saveLogLocal(remoteLog, markDirty: false);
        return remoteLog;
      }
      // Remote miss — still try local draft/cache (common for same-day logging).
      return localCached;
    } catch (e) {
      debugPrint('Error getting food log for date: $e');
      try {
        return await loadLogLocal(date);
      } on Object {
        return null;
      }
    }
  }

  final Map<String, Future<void>> _dateSaveLocks = <String, Future<void>>{};

  /// Save food log for a specific date (serialized per date to prevent duplicate rows)
  Future<void> saveLog(FoodLog log, {bool trackRanking = true}) {
    final dateKey = log.logDate.toIso8601String().substring(0, 10);
    final prev = _dateSaveLocks[dateKey] ?? Future<void>.value();
    final next = prev.catchError((_) {}).then(
          (_) => _saveLogSerialized(log, trackRanking: trackRanking),
        );
    _dateSaveLocks[dateKey] = next;
    return next.whenComplete(() {
      if (identical(_dateSaveLocks[dateKey], next)) {
        _dateSaveLocks.remove(dateKey);
      }
    });
  }

  Future<void> _saveLogSerialized(FoodLog log, {bool trackRanking = true}) async {
    try {
      final client = GymBackend.instance.client;
      final userId = await _getCurrentUserId();
      if (userId == null) throw Exception('User not authenticated');

      final logJson = log.toJson();
      final dateString = log.logDate.toIso8601String().substring(0, 10);

      // If offline, save locally and return
      final isOnline = await ConnectivityService.instance.checkNow();
      if (!isOnline) {
        await saveLogLocal(log);
        return;
      }

      // Retry mechanism for network operations
      int retryCount = 0;
      const maxRetries = 3;
      bool success = false;
      Map<String, dynamic>? existing;

      // Check if log exists for this date (with retry)
      while (!success && retryCount < maxRetries) {
        try {
          existing = await client
              .from(_tableName)
              .select('id')
              .eq('user_id', userId)
              .eq('log_date', dateString)
              .maybeSingle();
          success = true;
        } catch (e) {
          retryCount++;
          final errorString = e.toString();
          final isNetworkError =
              errorString.contains('SocketException') ||
              errorString.contains('ClientException') ||
              errorString.contains('Connection reset') ||
              errorString.contains('Connection refused');

          if (isNetworkError && retryCount < maxRetries) {
            debugPrint(
              'Network error checking existing log (attempt $retryCount/$maxRetries): $e',
            );
            await Future<void>.delayed(Duration(seconds: retryCount * 2));
          } else {
            // If it's not a network error or max retries reached, save locally and rethrow
            debugPrint('Error checking existing log: $e');
            await saveLogLocal(log);
            rethrow;
          }
        }
      }

      // شِل خالی روز جدید را به سرور نفرست — فقط local بماند.
      // در غیر این صورت هر باز شدن صفحهٔ تغذیه، ۶ وعدهٔ پوچ در آمار می‌نشیند.
      if (!_logHasFoodEntries(log) && existing == null) {
        await saveLogLocal(log);
        return;
      }

      // Retry mechanism for update/insert operations
      retryCount = 0;
      success = false;

      while (!success && retryCount < maxRetries) {
        try {
          final payload = <String, dynamic>{
            'meals': logJson['meals'],
            'supplements': logJson['supplements'] ?? <dynamic>[],
            'updated_at': DateTime.now().toIso8601String(),
          };
          if (existing != null) {
            await client
                .from(_tableName)
                .update(payload)
                .eq('id', existing['id'] as String);
          } else {
            await client.from(_tableName).insert({
              'user_id': userId,
              'log_date': dateString,
              ...payload,
              'created_at': DateTime.now().toIso8601String(),
            });
          }
          success = true;
          await saveLogLocal(log, markDirty: false);
          if (trackRanking && _logHasFoodEntries(log)) {
            _scheduleRankingSideEffects(userId);
          }
        } catch (e) {
          retryCount++;
          final errorString = e.toString();
          final isNetworkError =
              errorString.contains('SocketException') ||
              errorString.contains('ClientException') ||
              errorString.contains('Connection reset') ||
              errorString.contains('Connection refused');

          if (isNetworkError && retryCount < maxRetries) {
            debugPrint(
              'Network error saving log (attempt $retryCount/$maxRetries): $e',
            );
            await Future<void>.delayed(Duration(seconds: retryCount * 2));
          } else {
            debugPrint('Error saving food log: $e');
            await saveLogLocal(log, markDirty: true);
            rethrow;
          }
        }
      }
    } catch (e) {
      debugPrint('Error saving food log: $e');
      try {
        await saveLogLocal(log, markDirty: true);
      } catch (localError) {
        debugPrint('Error saving log locally: $localError');
      }
      rethrow;
    }
  }

  String _localScope() {
    final uid = _cachedProfileUserId ?? GymBackend.instance.client.auth.currentUser?.id;
    return (uid == null || uid.isEmpty) ? 'anon' : uid;
  }

  String _localPrefix() => 'food_log_${_localScope()}_';
  String _dirtyKey(DateTime date) {
    final d = date.toIso8601String().substring(0, 10);
    return 'food_log_dirty_${_localScope()}_$d';
  }

  Future<bool> _isDirty(DateTime date) async {
    await _getCurrentUserId();
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_dirtyKey(date)) ?? false;
  }

  Future<void> _setDirty(DateTime date, bool dirty) async {
    await _getCurrentUserId();
    final prefs = await SharedPreferences.getInstance();
    if (dirty) {
      await prefs.setBool(_dirtyKey(date), true);
    } else {
      await prefs.remove(_dirtyKey(date));
    }
  }

  /// Save food log locally for a specific date (scoped per userId)
  Future<void> saveLogLocal(FoodLog log, {bool markDirty = true}) async {
    await _getCurrentUserId();
    final prefs = await SharedPreferences.getInstance();
    final dateString = log.logDate.toIso8601String().substring(0, 10);
    await prefs.setString(
      '${_localPrefix()}$dateString',
      jsonEncode(log.toJson()),
    );
    await _setDirty(log.logDate, markDirty && _logHasFoodEntries(log));
  }

  /// Load food log locally for a specific date (scoped per userId)
  Future<FoodLog?> loadLogLocal(DateTime date) async {
    await _getCurrentUserId();
    final prefs = await SharedPreferences.getInstance();
    final dateString = date.toIso8601String().substring(0, 10);
    final jsonStr = prefs.getString('${_localPrefix()}$dateString');
    if (jsonStr == null) return null;
    final jsonMap = jsonDecode(jsonStr);
    return FoodLog.fromJson(jsonMap as Map<String, dynamic>);
  }

  /// Save last selected session for a date
  Future<void> saveLastSessionLocal(DateTime date, int session) async {
    final prefs = await SharedPreferences.getInstance();
    final dateString = date.toIso8601String().substring(0, 10);
    await prefs.setInt(
      'food_log_last_session_${_localScope()}_$dateString',
      session,
    );
  }

  /// Load last selected session for a date
  Future<int?> loadLastSessionLocal(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final dateString = date.toIso8601String().substring(0, 10);
    return prefs.getInt('food_log_last_session_${_localScope()}_$dateString');
  }

  /// Save last selected plan for a date
  Future<void> saveLastPlanLocal(DateTime date, String planId) async {
    final prefs = await SharedPreferences.getInstance();
    final dateString = date.toIso8601String().substring(0, 10);
    await prefs.setString(
      'food_log_last_plan_${_localScope()}_$dateString',
      planId,
    );
  }

  /// Load last selected plan for a date
  Future<String?> loadLastPlanLocal(DateTime date) async {
    final prefs = await SharedPreferences.getInstance();
    final dateString = date.toIso8601String().substring(0, 10);
    return prefs.getString('food_log_last_plan_${_localScope()}_$dateString');
  }

  /// Get food logs for a date range
  Future<List<FoodLog>> getLogsForDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final client = GymBackend.instance.client;
      final userId = await _getCurrentUserId();
      if (userId == null) throw Exception('User not authenticated');

      final startDateString = startDate.toIso8601String().substring(0, 10);
      final endDateString = endDate.toIso8601String().substring(0, 10);

      // If offline, return local aggregate (best-effort)
      final isOnline = await ConnectivityService.instance.checkNow();
      if (!isOnline) {
        final dates = await listLocalLogDates();
        final inRange = dates.where(
          (d) =>
              !d.isBefore(DateTime.parse(startDateString)) &&
              !d.isAfter(DateTime.parse(endDateString)),
        );
        final logs = <FoodLog>[];
        for (final d in inRange) {
          final l = await loadLogLocal(d);
          if (l != null) logs.add(l);
        }
        return logs;
      }

      final response = await client
          .from(_tableName)
          .select()
          .eq('user_id', userId)
          .gte('log_date', startDateString)
          .lte('log_date', endDateString)
          .order('log_date');

      return response.map(FoodLog.fromJson).toList();
    } catch (e) {
      debugPrint('Error getting food logs for date range: $e');
      return [];
    }
  }

  /// Delete food log for a specific date (both local cache & server)
  Future<void> deleteLogForDate(DateTime date) async {
    try {
      final client = GymBackend.instance.client;
      final userId = await _getCurrentUserId();
      if (userId == null) throw Exception('User not authenticated');

      final dateString = date.toIso8601String().substring(0, 10);
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('${_localPrefix()}$dateString');
      await _setDirty(date, false);

      final isOnline = await ConnectivityService.instance.checkNow();
      if (!isOnline) return;

      await client
          .from(_tableName)
          .delete()
          .eq('user_id', userId)
          .eq('log_date', dateString);
    } catch (e) {
      debugPrint('Error deleting food log: $e');
      rethrow;
    }
  }

  /// Get all food logs for current user
  Future<List<FoodLog>> getAllLogs() async {
    try {
      final client = GymBackend.instance.client;
      final userId = await _getCurrentUserId();
      if (userId == null) throw Exception('User not authenticated');

      final response = await client
          .from(_tableName)
          .select()
          .eq('user_id', userId)
          .order('log_date', ascending: false);

      return response.map(FoodLog.fromJson).toList();
    } catch (e) {
      debugPrint('Error getting all food logs: $e');
      return [];
    }
  }

  /// Get real nutrition summary for a date range (unit-accurate O(N))
  Future<Map<String, double>> getNutritionSummary(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final logs = await getLogsForDateRange(startDate, endDate);
      if (logs.isEmpty) {
        return {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0};
      }
      final allFoods = await FoodService().getFoods();
      final foodsById = MealLogUtils.indexFoods(allFoods);

      double totalCalories = 0;
      double totalProtein = 0;
      double totalCarbs = 0;
      double totalFat = 0;

      for (final log in logs) {
        final dayTotals = MealLogUtils.calculateTotals(
          log.meals,
          allFoods,
          foodsById: foodsById,
        );
        totalCalories += dayTotals['calories'] ?? 0;
        totalProtein += dayTotals['protein'] ?? 0;
        totalCarbs += dayTotals['carbs'] ?? 0;
        totalFat += dayTotals['fat'] ?? 0;
      }

      return {
        'calories': totalCalories,
        'protein': totalProtein,
        'carbs': totalCarbs,
        'fat': totalFat,
      };
    } catch (e) {
      debugPrint('Error getting nutrition summary: $e');
      return {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0};
    }
  }

  /// List all locally saved food log dates for current user
  Future<List<DateTime>> listLocalLogDates() async {
    final prefs = await SharedPreferences.getInstance();
    final prefix = _localPrefix();
    final keys = prefs.getKeys();
    final logKeys = keys
        .where(
          (k) =>
              k.startsWith(prefix) &&
              !k.startsWith('food_log_dirty_') &&
              !k.startsWith('food_log_last_'),
        )
        .toList();
    return logKeys
        .map((k) {
          final dateStr = k.substring(prefix.length);
          return DateTime.tryParse(dateStr) ?? DateTime(2000);
        })
        .where((d) => d.year > 2000)
        .toList();
  }

  /// Sync only dirty (unsynced offline) local logs to database
  Future<void> syncAllLocalLogsToDatabase() async {
    final isOnline = await ConnectivityService.instance.checkNow();
    if (!isOnline) return;

    final prefs = await SharedPreferences.getInstance();
    final dirtyPrefix = 'food_log_dirty_${_localScope()}_';
    final dirtyKeys = prefs
        .getKeys()
        .where((k) => k.startsWith(dirtyPrefix))
        .toList();
    for (final dKey in dirtyKeys) {
      final dateStr = dKey.substring(dirtyPrefix.length);
      final parsed = DateTime.tryParse(dateStr);
      if (parsed == null) {
        await prefs.remove(dKey);
        continue;
      }
      final log = await loadLogLocal(parsed);
      if (log != null && _logHasFoodEntries(log)) {
        try {
          await saveLog(log, trackRanking: false);
        } catch (_) {
          // Still offline/failed — keep dirty flag for next sync
        }
      } else {
        await prefs.remove(dKey);
      }
    }
  }
}
