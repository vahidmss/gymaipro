import 'package:flutter/foundation.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت سیستم دعوت و کد معرف
/// کد معرف همان username کاربر است
class ReferralService {
  factory ReferralService() => _instance;
  ReferralService._internal();
  static final ReferralService _instance = ReferralService._internal();
  final BackendClient _client = GymBackend.instance.client;
  final ProfileRepository _profiles = ProfileRepository.instance;

  /// ثبت کد معرف هنگام ثبت‌نام
  /// [referrerUsername] نام کاربری شخصی که دعوت کرده است
  /// [newUserId] شناسه کاربر جدید که ثبت‌نام می‌کند
  Future<bool> registerReferral({
    required String referrerUsername,
    required String newUserId,
  }) async {
    if (_client.auth.currentUser?.id != newUserId) return false;
    try {
      return (await FinanceApi.post('/client/referrals', {
            'username': referrerUsername,
          }))['success'] ==
          true;
    } catch (_) {
      return false;
    }
  }

  /// افزایش تعداد referrals کاربر

  /// دریافت تعداد referrals کاربر فعلی
  Future<int> getTotalReferrals() async {
    try {
      return ((await FinanceApi.get('/client/referrals'))['total_referrals']
              as num)
          .toInt();
    } catch (_) {
      return 0;
    }
  }

  /// دریافت username کاربری که این کاربر را دعوت کرده است
  Future<String?> getReferrerUsername() async {
    try {
      return (await FinanceApi.get('/client/referrals'))['referrer_username']
          as String?;
    } catch (_) {
      return null;
    }
  }

  /// بررسی اینکه آیا username معتبر است (برای کد معرف)
  Future<bool> isValidReferrerUsername(String username) async {
    try {
      if (username.isEmpty) return false;

      final profile = await _profiles.fetchProfileByUsername(username);

      final currentUser = _client.auth.currentUser;
      if (currentUser != null && profile != null) {
        final profileId = profile['id'] as String;
        if (profileId == currentUser.id) {
          return false;
        }
      }

      return profile != null;
    } catch (e) {
      debugPrint('❌ Error validating referrer username: $e');
      return false;
    }
  }

  /// دریافت لیست کاربرانی که این کاربر دعوت کرده است
  Future<List<Map<String, dynamic>>> getReferredUsers() async {
    try {
      return ((await FinanceApi.get('/client/referrals'))['users'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
