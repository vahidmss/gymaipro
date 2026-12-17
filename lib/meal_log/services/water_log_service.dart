import 'dart:async';

import 'package:gymaipro/my_club/services/athlete_hub_service.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ثبت آب روزانه — کش فوری لوکال (SharedPreferences) + همگام‌سازی واقعی با سرور (`/athlete/hub/water`).
class WaterLogService {
  WaterLogService();

  static const int glassMl = 250;
  static const int defaultTargetMl = 2500;
  static const int minTargetMl = 1500;
  static const int maxTargetMl = 4500;

  Future<String> _resolveScope(String? userId) async {
    if (userId != null && userId.isNotEmpty) return userId;
    final authId = await AuthHelper.getCurrentUserId();
    if (authId != null && authId.isNotEmpty) return authId;
    return 'local';
  }

  String _key(String scope, DateTime date) {
    final d = date.toIso8601String().substring(0, 10);
    return 'water_log_${scope}_$d';
  }

  String _dirtyKey(String scope, DateTime date) {
    final d = date.toIso8601String().substring(0, 10);
    return 'water_log_dirty_${scope}_$d';
  }

  Future<void> cacheLocalMl({
    required DateTime date,
    required int ml,
    String? userId,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scope = await _resolveScope(userId);
    final clamped = ml < 0 ? 0 : ml;
    await prefs.setInt(_key(scope, date), clamped);
  }

  Future<int> getMl({
    required DateTime date,
    String? userId,
    bool syncRemote = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scope = await _resolveScope(userId);
    final key = _key(scope, date);
    final dirtyKey = _dirtyKey(scope, date);
    final localVal = prefs.getInt(key) ?? 0;
    final isDirty = prefs.getBool(dirtyKey) ?? false;

    if (!syncRemote || scope == 'local') return localVal;

    if (isDirty) {
      try {
        await AthleteHubService.instance.upsertWater(
          date: date,
          amountMl: localVal,
        );
        await prefs.remove(dirtyKey);
      } catch (_) {}
      return localVal;
    }

    try {
      final remote = await AthleteHubService.instance.getWater(date: date);
      if (remote.amountMl != localVal) {
        await prefs.setInt(key, remote.amountMl);
      }
      return remote.amountMl;
    } catch (_) {
      return localVal;
    }
  }

  Future<void> setMl({
    required DateTime date,
    required int ml,
    String? userId,
    int? targetMl,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final scope = await _resolveScope(userId);
    final clamped = ml.clamp(0, 15000);
    await prefs.setInt(_key(scope, date), clamped);
    await prefs.setBool(_dirtyKey(scope, date), true);

    if (scope == 'local') return;
    try {
      await AthleteHubService.instance.upsertWater(
        date: date,
        amountMl: clamped,
        targetMl: targetMl,
      );
      await prefs.remove(_dirtyKey(scope, date));
    } catch (_) {
      // Keep dirty flag for next sync when online
    }
  }

  Future<int> addGlass({
    required DateTime date,
    String? userId,
    int glasses = 1,
    int? targetMl,
  }) async {
    final current = await getMl(
      date: date,
      userId: userId,
      syncRemote: false,
    );
    final next = current + (glassMl * glasses);
    await setMl(date: date, ml: next, userId: userId, targetMl: targetMl);
    return next;
  }

  Future<int> removeGlass({
    required DateTime date,
    String? userId,
    int glasses = 1,
    int? targetMl,
  }) async {
    final current = await getMl(
      date: date,
      userId: userId,
      syncRemote: false,
    );
    final next = (current - glassMl * glasses).clamp(0, 15000);
    await setMl(date: date, ml: next, userId: userId, targetMl: targetMl);
    return next;
  }

  /// هدف تقریبی از وزن پروفایل (۳۵ ml/kg؛ فعال‌تر = بیشتر).
  static int targetMlFromProfile(Map<String, dynamic>? profile) {
    if (profile == null) return defaultTargetMl;
    final weight = _readWeight(profile);
    if (weight == null || weight <= 0) return defaultTargetMl;

    var mlPerKg = 35.0;
    final activity = (profile['activity_level'] ??
            profile['experience_level'] ??
            '')
        .toString()
        .toLowerCase();
    if (activity.contains('very') ||
        activity.contains('extra') ||
        activity.contains('خیلی')) {
      mlPerKg = 45;
    } else if (activity.contains('moderate') ||
        activity.contains('متوسط') ||
        activity.contains('active')) {
      mlPerKg = 40;
    }

    final target = (weight * mlPerKg).round();
    return target.clamp(minTargetMl, maxTargetMl);
  }

  static double? _readWeight(Map<String, dynamic> profile) {
    final raw = profile['weight'];
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.replaceAll(',', '.'));
    return null;
  }

  static int glassCountForTarget(int targetMl) {
    final n = (targetMl / glassMl).ceil();
    return n.clamp(4, 10);
  }
}
