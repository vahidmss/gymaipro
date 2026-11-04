import 'package:flutter/foundation.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';

/// سرویس مدیریت AI Trainer
class AITrainerService {
  static const String systemUsername = 'gymai_trainer';
  static const String avatarAssetPath = 'images/GymAI.jpg';

  /// شناسه AI Trainer (cache شده)
  static String? _aiTrainerId;

  /// دریافت شناسه AI Trainer
  static Future<String?> getAITrainerId() async {
    if (_aiTrainerId != null) {
      debugPrint('AI Trainer ID از cache: $_aiTrainerId');
      return _aiTrainerId;
    }

    try {
      debugPrint('جستجوی AI Trainer در دیتابیس...');

      final configuredId = AppConfig.aiTrainerProfileId.trim();
      if (configuredId.isNotEmpty) {
        final byId = await ProfileRepository.instance.fetchProfile(
          configuredId,
        );
        if (byId != null) {
          _aiTrainerId = byId['id'] as String;
          debugPrint('AI Trainer ID پیدا شد با config: $_aiTrainerId');
          return _aiTrainerId;
        }
      }

      final byUsername = await ProfileRepository.instance
          .fetchProfileByUsername(systemUsername);
      if (byUsername != null) {
        _aiTrainerId = byUsername['id'] as String;
        final role = byUsername['role']?.toString() ?? '';
        if (role != 'trainer') {
          debugPrint(
            'AI Trainer با username پیدا شد ولی role=$role است (trainer انتظار می‌رود)',
          );
        } else {
          debugPrint('AI Trainer ID پیدا شد با username: $_aiTrainerId');
        }
        return _aiTrainerId;
      }

      debugPrint('AI Trainer پیدا نشد!');
      return null;
    } catch (e) {
      debugPrint('خطا در دریافت شناسه AI Trainer: $e');
      return null;
    }
  }

  /// بررسی وجود AI Trainer
  static Future<bool> isAITrainerExists() async {
    final id = await getAITrainerId();
    return id != null;
  }

  /// ایجاد AI Trainer اگر وجود نداشته باشد
  static Future<String?> ensureAITrainerExists() => getAITrainerId();

  // System accounts are provisioned by the server bootstrap only.
  static Future<bool> createAITrainerIfNotExists() => isAITrainerExists();

  static Future<Map<String, dynamic>?> getAITrainerProfile() async {
    try {
      return await ProfileRepository.instance.fetchProfileByUsername(
        systemUsername,
      );
    } catch (e) {
      debugPrint('خطا در دریافت پروفایل AI Trainer: $e');
      return null;
    }
  }

  /// به‌روزرسانی آمار AI Trainer
  // Counts are computed by the server from accepted relationships and reviews.
  static Future<void> updateAITrainerStats({
    int? programCount,
    int? reviewCount,
    int? studentCount,
  }) async {
    await getAITrainerProfile();
  }

  static bool isGymaiTrainer({
    String? userId,
    String? username,
    String? firstName,
    String? lastName,
  }) {
    final configuredId = AppConfig.aiTrainerProfileId;
    if (userId != null && userId.isNotEmpty && userId == configuredId) {
      return true;
    }
    if (_aiTrainerId != null && userId != null && userId == _aiTrainerId) {
      return true;
    }
    return _looksLikeGymaiName(
      firstName: firstName,
      lastName: lastName,
      username: username,
    );
  }

  static bool _looksLikeGymaiName({
    String? firstName,
    String? lastName,
    String? username,
  }) {
    final u = username?.trim().toLowerCase() ?? '';
    if (u == systemUsername || u.contains('gymai') || u.contains('gym_ai')) {
      return true;
    }

    final full = '${firstName ?? ''} ${lastName ?? ''}'.trim().toLowerCase();
    if (full.contains('gymai') || full.contains('gym ai')) return true;

    final display = '${firstName ?? ''} ${lastName ?? ''}'.trim();
    if (display == AppConfig.gymAiDisplayName) return true;

    final compact = display.replaceAll(RegExp(r'[\s\u200c]'), '');
    if (compact.contains('جیم') &&
        (compact.contains('ای') || compact.contains('آی'))) {
      return true;
    }
    return false;
  }

  static Future<String?> resolveTrainerIdForAiPrograms() async {
    final cached = await getAITrainerId();
    if (cached != null && cached.isNotEmpty) return cached;
    return null;
  }

  static Future<Map<String, dynamic>?> getDisplayProfile() =>
      getAITrainerProfile();

  static String displayNameFromProfile(Map<String, dynamic>? profile) {
    if (profile == null) return AppConfig.gymAiDisplayName;
    final first = (profile['first_name'] as String?)?.trim() ?? '';
    final last = (profile['last_name'] as String?)?.trim() ?? '';
    final full = '$first $last'.trim();
    if (full.isNotEmpty) return full;
    final username = (profile['username'] as String?)?.trim() ?? '';
    if (username == systemUsername) return AppConfig.gymAiDisplayName;
    if (username.isNotEmpty) return username;
    return AppConfig.gymAiDisplayName;
  }

  static Future<void> syncActiveStudentCount() async {
    await getAITrainerProfile();
  }
}
