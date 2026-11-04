import 'package:gymaipro/core/api_client.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/achievements/services/achievement_service.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت streak (روزهای پشت سر هم استفاده از اپ)
class StreakService {
  factory StreakService() => _instance;
  StreakService._internal();
  static final StreakService _instance = StreakService._internal();

  final BackendClient _client = GymBackend.instance.client;

  static DateTime? _lastStreakSessionDay;
  static bool _membershipAchievementsUpdatedThisSession = false;

  /// به‌روزرسانی streak هنگام ورود کاربر
  /// این متد باید در app startup یا login صدا زده شود
  Future<void> updateLoginStreak() async {
    try {
      if (_client.auth.currentUser == null) return;
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/gamification/login',
      );
      SimpleProfileService.invalidateCache();
      await _updateStreakAchievements(
        (response.data?['login_streak'] as num?)?.toInt() ?? 0,
      );
    } catch (e) {
      debugPrint('❌ Error updating login streak: $e');
    }
  }

  /// به‌روزرسانی دستاوردهای streak
  Future<void> _updateStreakAchievements(int currentStreak) async {
    try {
      final achievementService = AchievementService.instance;

      // به‌روزرسانی دستاوردهای streak
      await achievementService.updateProgress('streak_3_days', currentStreak);
      await achievementService.updateProgress('streak_10_days', currentStreak);
      await achievementService.updateProgress('streak_30_days', currentStreak);

      debugPrint('✅ Streak achievements updated: $currentStreak days');
    } catch (e) {
      debugPrint('❌ Error updating streak achievements: $e');
    }
  }

  /// محاسبه و به‌روزرسانی دستاوردهای membership (روزهای عضویت)
  Future<void> updateMembershipAchievements() async {
    if (_membershipAchievementsUpdatedThisSession) {
      if (kDebugMode) {
        debugPrint(
          'ℹ️ Membership achievements skipped (already ran this session)',
        );
      }
      return;
    }
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (profile == null) {
        debugPrint('⚠️ Profile not found, skipping membership achievements');
        return;
      }

      final createdAtStr = profile['created_at'] as String?;
      if (createdAtStr == null || createdAtStr.isEmpty) {
        debugPrint(
          '⚠️ Created date not found, skipping membership achievements',
        );
        return;
      }

      final createdAt = DateTime.parse(createdAtStr);
      final today = DateTime.now();
      final daysSinceMembership = today.difference(createdAt).inDays;

      debugPrint('📅 Days since membership: $daysSinceMembership');

      final achievementService = AchievementService.instance;

      // به‌روزرسانی دستاوردهای membership
      await achievementService.updateProgress(
        'membership_10_days',
        daysSinceMembership,
      );
      await achievementService.updateProgress(
        'membership_30_days',
        daysSinceMembership,
      );
      await achievementService.updateProgress(
        'membership_90_days',
        daysSinceMembership,
      );
      await achievementService.updateProgress(
        'membership_1_year',
        daysSinceMembership,
      );

      debugPrint(
        '✅ Membership achievements updated: $daysSinceMembership days',
      );
      _membershipAchievementsUpdatedThisSession = true;
    } catch (e) {
      debugPrint('❌ Error updating membership achievements: $e');
    }
  }

  /// دریافت streak فعلی کاربر
  Future<int> getCurrentStreak() async {
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (profile == null) return 0;

      return (profile['login_streak'] as int?) ?? 0;
    } catch (e) {
      debugPrint('❌ Error getting current streak: $e');
      return 0;
    }
  }

  /// دریافت longest streak کاربر
  Future<int> getLongestStreak() async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/gamification/score',
      );
      return (response.data?['longestStreak'] as num?)?.toInt() ?? 0;
    } catch (e) {
      debugPrint('❌ Error getting longest streak: $e');
      return 0;
    }
  }

  /// دریافت زنجیره (فعلی و طولانی‌ترین) برای یک پروفایل مشخص (مثلاً در پروفایل دیگران)
  static Future<({int current, int longest})> getStreakForUser(
    String profileId,
  ) async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/gamification/score',
        queryParameters: {'user_id': profileId},
      );
      final row = response.data!;
      return (
        current: (row['currentStreak'] as num?)?.toInt() ?? 0,
        longest: (row['longestStreak'] as num?)?.toInt() ?? 0,
      );
    } catch (e) {
      debugPrint('❌ Error getting streak for user: $e');
      return (current: 0, longest: 0);
    }
  }
}
