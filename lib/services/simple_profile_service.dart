import 'package:flutter/foundation.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/dashboard/services/dashboard_profile_mapper.dart';
import 'package:gymaipro/meal_log/models/nutrition_goal.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/core/backend_client.dart';

// Removed dependency on ProfileService to keep a single source if we deprecate it

class SimpleProfileService {
  static BackendClient get client => GymBackend.instance.client;

  // In-memory cache to prevent repeated GymBackend queries/rebuild churn
  static Map<String, dynamic>? _cachedProfile;
  static DateTime? _cachedProfileAt;
  static Future<Map<String, dynamic>?>? _inFlightProfile;
  static String? _inFlightProfileUserId;
  static const Duration _profileCacheTtl = Duration(seconds: 45);

  static void _log(String msg) {
    if (kDebugMode) {
      // Using print for consistency with existing logs
      // ignore: avoid_print
      debugPrint(msg);
    }
  }

  static void invalidateCache() {
    _cachedProfile = null;
    _cachedProfileAt = null;
    // Do NOT clear `_inFlightProfile` here — waiters may still be awaiting it.
  }

  static bool _matchesCurrentAuthUser(Map<String, dynamic> profile) {
    final currentUserId = client.auth.currentUser?.id;
    if (currentUserId == null || currentUserId.isEmpty) return false;
    final id = profile['id']?.toString();
    final authUserId = profile['auth_user_id']?.toString();
    return id == currentUserId || authUserId == currentUserId;
  }

  /// خواندن کش بدون I/O — برای جلوگیری از بن‌بست با `_inFlightProfile`.
  static Map<String, dynamic>? peekCachedProfile() {
    if (_cachedProfile == null ||
        _cachedProfileAt == null ||
        !_matchesCurrentAuthUser(_cachedProfile!)) {
      return null;
    }
    if (DateTime.now().difference(_cachedProfileAt!) >= _profileCacheTtl) {
      return null;
    }
    return _cachedProfile;
  }

  static void _warmDashboardProfileCache(Map<String, dynamic> profile) {
    try {
      final userId = profile['id']?.toString();
      final currentUserId = client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) return;
      if (currentUserId != null &&
          userId != currentUserId &&
          profile['auth_user_id']?.toString() != currentUserId) {
        return;
      }
      DashboardCacheService().setProfileData(
        DashboardProfileMapper.fromRaw(profile),
      );
    } catch (_) {}
  }

  static const Set<String> _presenceOnlyKeys = {
    'last_active_at',
    'last_seen_at',
    'is_online',
    'updated_at',
  };

  static bool _isPresenceOnlyUpdate(Map<String, dynamic> updates) {
    if (updates.isEmpty) return false;
    return updates.keys.every(_presenceOnlyKeys.contains);
  }

  static void _patchCachedProfile(Map<String, dynamic> updates) {
    if (_cachedProfile == null || !_matchesCurrentAuthUser(_cachedProfile!)) {
      return;
    }
    _cachedProfile!.addAll(updates);
    _cachedProfileAt = DateTime.now();
  }

  /// Public cache patch used when nutrition goal is saved locally first.
  static void patchCachedProfileFields(Map<String, dynamic> updates) {
    _patchCachedProfile(updates);
  }

  static Future<void> testCurrentUser() async {
    _log('=== TESTING CURRENT USER ===');

    final authUser = client.auth.currentUser;
    _log('Auth user: ${authUser?.id}');

    // mock removed

    final profile = await getCurrentProfile();
    _log('Profile found: ${profile != null}');
    if (profile != null) {
      _log('Profile username: ${profile['username']}');
      _log('Profile phone: ${profile['phone_number']}');
    }

    _log('=== END TEST ===');
  }

  /// نقش کاربر از کش در حافظه (بدون درخواست شبکه).
  static String? get cachedRole {
    final cached = peekCachedProfile();
    if (cached == null) return null;
    return (cached['role'] as String?) ?? 'athlete';
  }

  /// شناسهٔ پروفایل از کش در حافظه (بدون درخواست شبکه).
  static String? get cachedProfileId {
    final cached = peekCachedProfile();
    if (cached == null) return null;
    final id = cached['id'];
    if (id is String && id.isNotEmpty) return id;
    return null;
  }

  // دریافت پروفایل کاربر فعلی
  static Future<Map<String, dynamic>?> getCurrentProfile() async {
    final userId = await AuthHelper.getCurrentUserId();
    if (userId == null) {
      invalidateCache();
      return null;
    }
    final cached = peekCachedProfile();
    if (cached != null &&
        ((cached['auth_user_id']?.toString() ?? cached['id']?.toString()) ==
            userId ||
            cached['id']?.toString() == userId)) {
      return cached;
    }
    if (_inFlightProfileUserId == userId && _inFlightProfile != null) {
      return _inFlightProfile;
    }
    final fetch = () async {
      try {
        final response = await client
            .from('profiles')
            .select()
            .eq('auth_user_id', userId)
            .maybeSingle();
        // An old account request may finish after a new login.
        final respAuthId = response?['auth_user_id']?.toString();
        final respId = response?['id']?.toString();
        if (client.auth.currentUser?.id != userId ||
            response == null ||
            (respAuthId != userId && respId != userId)) {
          return null;
        }
        _cachedProfile = response;
        _cachedProfileAt = DateTime.now();
        _warmDashboardProfileCache(response);
        return response;
      } catch (e) {
        _log('Profile fetch failed: $e');
        return null;
      }
    }();
    _inFlightProfile = fetch;
    _inFlightProfileUserId = userId;
    try {
      return await fetch;
    } finally {
      if (identical(_inFlightProfile, fetch)) {
        _inFlightProfile = null;
        _inFlightProfileUserId = null;
      }
    }
  }

  /// Helper function برای query کردن profile کاربر فعلی با select خاص
  /// از همان منطق SimpleProfileService استفاده می‌کند (auth_user_id اول، سپس id)
  static Future<Map<String, dynamic>?> queryCurrentUserProfile({
    String select = '*',
  }) async {
    try {
      final userId = await AuthHelper.getCurrentUserId();
      if (userId == null) return null;

      // 1) Preferred: match by auth_user_id
      var response = await client
          .from('profiles')
          .select(select)
          .eq('auth_user_id', userId)
          .maybeSingle();

      // 2) Fallback: legacy schema where profiles.id == auth.users.id
      response ??= await client
          .from('profiles')
          .select(select)
          .eq('id', userId)
          .maybeSingle();

      return response;
    } catch (e) {
      _log('Error querying current user profile: $e');
      return null;
    }
  }

  // به‌روزرسانی پروفایل
  static Future<bool> updateProfile(Map<String, dynamic> updates) async {
    try {
      // IMPORTANT:
      // In this project, `profiles.id` can be different from `auth.users.id` for legacy data.
      // Always update the effective profile id we actually loaded (includes phone fallback).
      final currentProfile = await getCurrentProfile();
      final profileId = currentProfile?['id'] as String?;
      if (profileId == null || profileId.isEmpty) {
        debugPrint('No profile found to update');
        return false;
      }

      // حذف فیلدهای غیرضروری از updates
      final cleanUpdates = Map<String, dynamic>.from(updates);
      cleanUpdates.remove('id'); // حذف id از updates
      cleanUpdates.remove('created_at'); // حذف created_at از updates
      // نقش فقط از طریق AdminService قابل تغییر است؛ جلوگیری از بازنویسی تصادفی
      cleanUpdates.remove('role');
      // username را تنها در صورتی حذف می‌کنیم که مقدار آن رشته خالی باشد
      if (cleanUpdates['username'] == null ||
          (cleanUpdates['username'] is String &&
              (cleanUpdates['username'] as String).isEmpty)) {
        cleanUpdates.remove('username');
      }

      // تبدیل فیلدهای numeric از string به double
      for (final key in [
        'weight',
        'height',
        'arm_circumference',
        'chest_circumference',
        'waist_circumference',
        'hip_circumference',
        'target_weight_kg',
        'weekly_rate_kg',
      ]) {
        if (cleanUpdates.containsKey(key) && cleanUpdates[key] != null) {
          final value = cleanUpdates[key];
          if (value is String && value.isNotEmpty) {
            try {
              cleanUpdates[key] = double.parse(value);
            } catch (e) {
              debugPrint('Error parsing $key as double: $e');
              cleanUpdates.remove(key);
            }
          } else if (value == '' || value == null) {
            cleanUpdates.remove(key);
          }
        }
      }

      cleanUpdates['updated_at'] = DateTime.now().toUtc().toIso8601String();

      final presenceOnly = _isPresenceOnlyUpdate(cleanUpdates);
      if (!presenceOnly) {
        debugPrint('Updating profile for profileId: $profileId');
        debugPrint('Updates: $updates');
        debugPrint('Clean updates: $cleanUpdates');
      }

      if (!presenceOnly) {
        final checkResponse = await client
            .from('profiles')
            .select('id, username, first_name, last_name')
            .eq('id', profileId)
            .maybeSingle();

        debugPrint('User check response: $checkResponse');

        if (checkResponse == null) {
          debugPrint('User not found in database!');
          return false;
        }
      }

      final response = await client
          .from('profiles')
          .update(cleanUpdates)
          .eq('id', profileId)
          .select();

      if (!presenceOnly) {
        debugPrint('Profile update response: $response');
      }

      if (response.isNotEmpty) {
        if (presenceOnly) {
          _patchCachedProfile(cleanUpdates);
        } else {
          _log('Profile updated successfully');
          try {
            DashboardCacheService().invalidateDashboard();
          } catch (_) {}
          invalidateCache();
        }
        return true;
      } else {
        if (!presenceOnly) {
          _log('Profile update failed - no response');
        }
        return false;
      }
    } catch (e) {
      _log('Error updating profile: $e');
      return false;
    }
  }

  /// به‌روزرسانی زمان آخرین فعالیت کاربر جاری.
  static Future<void> updateLastActiveAt() async {
    await updateProfile({
      'last_active_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  // ذخیره نام و نام خانوادگی
  static Future<bool> updateName(String firstName, String lastName) async {
    try {
      final updates = {'first_name': firstName, 'last_name': lastName};

      return await updateProfile(updates);
    } catch (e) {
      debugPrint('Error updating name: $e');
      return false;
    }
  }

  // ذخیره اطلاعات شخصی
  static Future<bool> updatePersonalInfo({
    String? bio,
    DateTime? birthDate,
    double? height,
    double? weight,
    String? gender,
  }) async {
    try {
      final updates = <String, dynamic>{};

      if (bio != null) updates['bio'] = bio;
      if (birthDate != null) {
        updates['birth_date'] = birthDate.toIso8601String().split('T')[0];
      }
      if (height != null) updates['height'] = height;
      if (weight != null) updates['weight'] = weight;
      if (gender != null) updates['gender'] = gender;

      return await updateProfile(updates);
    } catch (e) {
      debugPrint('Error updating personal info: $e');
      return false;
    }
  }

  // ذخیره اطلاعات فیزیکی
  static Future<bool> updatePhysicalInfo({
    double? armCircumference,
    double? chestCircumference,
    double? waistCircumference,
    double? hipCircumference,
  }) async {
    try {
      final updates = <String, dynamic>{};

      if (armCircumference != null) {
        updates['arm_circumference'] = armCircumference;
      }
      if (chestCircumference != null) {
        updates['chest_circumference'] = chestCircumference;
      }
      if (waistCircumference != null) {
        updates['waist_circumference'] = waistCircumference;
      }
      if (hipCircumference != null) {
        updates['hip_circumference'] = hipCircumference;
      }

      return await updateProfile(updates);
    } catch (e) {
      debugPrint('Error updating physical info: $e');
      return false;
    }
  }

  // ذخیره اهداف تناسب اندام
  static Future<bool> updateFitnessGoals(List<String> goals) async {
    try {
      return await updateProfile({'fitness_goals': goals});
    } catch (e) {
      debugPrint('Error updating fitness goals: $e');
      return false;
    }
  }

  /// Persists nutrition calorie goal columns on profiles.
  static Future<bool> updateNutritionGoal(
    NutritionGoal goal, {
    bool clearReachedAt = false,
  }) async {
    try {
      return await updateProfile(
        goal.toProfileUpdates(clearReachedAt: clearReachedAt),
      );
    } catch (e) {
      debugPrint('Error updating nutrition goal: $e');
      return false;
    }
  }

  // ذخیره شرایط پزشکی
  static Future<bool> updateMedicalConditions(List<String> conditions) async {
    try {
      return await updateProfile({'medical_conditions': conditions});
    } catch (e) {
      debugPrint('Error updating medical conditions: $e');
      return false;
    }
  }

  // ذخیره ترجیحات غذایی
  static Future<bool> updateDietaryPreferences(List<String> preferences) async {
    try {
      return await updateProfile({'dietary_preferences': preferences});
    } catch (e) {
      debugPrint('Error updating dietary preferences: $e');
      return false;
    }
  }

  // ذخیره سطح تجربه
  static Future<bool> updateExperienceLevel(String level) async {
    try {
      return await updateProfile({'experience_level': level});
    } catch (e) {
      debugPrint('Error updating experience level: $e');
      return false;
    }
  }

  // ذخیره روزهای تمرین ترجیحی
  static Future<bool> updatePreferredTrainingDays(List<String> days) async {
    try {
      return await updateProfile({'preferred_training_days': days});
    } catch (e) {
      debugPrint('Error updating preferred training days: $e');
      return false;
    }
  }

  // ذخیره زمان تمرین ترجیحی
  static Future<bool> updatePreferredTrainingTime(String time) async {
    try {
      return await updateProfile({'preferred_training_time': time});
    } catch (e) {
      debugPrint('Error updating preferred training time: $e');
      return false;
    }
  }
}
