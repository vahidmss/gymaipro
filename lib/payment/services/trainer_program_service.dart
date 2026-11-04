import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/core/backend_client.dart';

// removed unused import

/// سرویس مدیریت برنامه‌های مربی
class TrainerProgramService {
  factory TrainerProgramService() => _instance;
  TrainerProgramService._internal();
  static final TrainerProgramService _instance =
      TrainerProgramService._internal();

  final BackendClient _client = GymBackend.instance.client;

  /// ثبت برنامه توسط مربی
  Future<bool> registerProgram({
    required String subscriptionId,
    required String trainerId,
    String? programDescription,
    Map<String, dynamic>? programData,
  }) async {
    final row = await _client
        .from('trainer_subscriptions')
        .select()
        .eq('id', subscriptionId)
        .single();
    final programId =
        programData?['id'] ?? programData?['program_id'] ?? row['program_id'];
    if (programId == null) return false;
    await FinanceApi.post('trainer-purchases/$subscriptionId/deliver', {
      'programId': programId,
      'programKind': row['service_type'] == 'diet' ? 'food' : 'workout',
    });
    return true;
  }

  /// ثبت اولین استفاده توسط کاربر
  Future<bool> recordFirstUsage({
    required String subscriptionId,
    required String userId,
  }) async {
    await FinanceApi.post('trainer-purchases/$subscriptionId/action', {
      'action': 'first_usage',
    });
    return true;
  }

  /// تکمیل برنامه
  Future<bool> completeProgram({
    required String subscriptionId,
    required String trainerId,
    String? completionNotes,
  }) async {
    await FinanceApi.post('trainer-purchases/$subscriptionId/action', {
      'action': 'complete',
    });
    return true;
  }

  /// دریافت اشتراک‌های در انتظار برنامه
  Future<List<Map<String, dynamic>>> getPendingPrograms(
    String trainerId,
  ) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select('''
            id,
            user_id,
            service_type,
            purchase_date,
            program_registration_date,
            program_status,
            trainer_delay_days
          ''')
          .eq('trainer_id', trainerId)
          .inFilter('status', ['paid', 'active'])
          .inFilter('program_status', ['not_started', 'delayed'])
          .order('purchase_date', ascending: true);

      return await _attachBuyerProfileSnapshots(
        (response as List).cast<Map<String, dynamic>>(),
      );
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت برنامه‌های در انتظار: $e');
      }
      return [];
    }
  }

  /// دریافت آمار برنامه‌های مربی
  Future<Map<String, dynamic>> getTrainerProgramStats(String trainerId) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select('program_status, created_at, program_registration_date')
          .eq('trainer_id', trainerId);

      final stats = <String, dynamic>{
        'total_programs': response.length,
        'not_started': 0,
        'in_progress': 0,
        'completed': 0,
        'delayed': 0,
        'average_delay_days': 0,
        'on_time_delivery_rate': 0.0,
      };

      int totalDelays = 0;
      int onTimeDeliveries = 0;

      for (final program in response) {
        final status = program['program_status'] as String;
        final createdAt = DateTime.parse(program['created_at'] as String);
        final registrationDate = program['program_registration_date'] != null
            ? DateTime.parse(program['program_registration_date'] as String)
            : null;

        stats[status] = (stats[status] as int) + 1;

        if (registrationDate != null) {
          final expectedDate = createdAt.add(const Duration(days: 1));
          if (registrationDate.isAfter(expectedDate)) {
            final delayDays = registrationDate.difference(expectedDate).inDays;
            totalDelays += delayDays;
          } else {
            onTimeDeliveries++;
          }
        }
      }

      if (response.isNotEmpty) {
        stats['average_delay_days'] = totalDelays / response.length;
        stats['on_time_delivery_rate'] =
            (onTimeDeliveries / response.length) * 100;
      }

      return stats;
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت آمار برنامه‌های مربی: $e');
      }
      return {};
    }
  }

  /// بررسی تاخیر برنامه‌ها
  Future<void> checkDelayedPrograms() async {
    await FinanceApi.post('escrow/refresh', {});
  }

  /// دریافت تاریخچه برنامه‌های مربی
  Future<List<Map<String, dynamic>>> getTrainerProgramHistory({
    required String trainerId,
    int? limit,
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    try {
      final base = _client.from('trainer_subscriptions').select('''
            id,
            user_id,
            service_type,
            status,
            program_status,
            purchase_date,
            program_registration_date,
            first_usage_date,
            trainer_delay_days
          ''');

      var filter = base.eq('trainer_id', trainerId);

      if (fromDate != null) {
        filter = filter.gte('purchase_date', fromDate.toIso8601String());
      }

      if (toDate != null) {
        filter = filter.lte('purchase_date', toDate.toIso8601String());
      }

      final ordered = filter.order('purchase_date', ascending: false);
      final response = await (limit != null ? ordered.limit(limit) : ordered);
      return await _attachBuyerProfileSnapshots(
        (response as List).cast<Map<String, dynamic>>(),
      );
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت تاریخچه برنامه‌های مربی: $e');
      }
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> _attachBuyerProfileSnapshots(
    List<Map<String, dynamic>> rows,
  ) async {
    if (rows.isEmpty) return rows;

    final userIds = rows
        .map((row) => row['user_id'] as String?)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (userIds.isEmpty) return rows;

    final profilesById = await ProfileRepository.instance.fetchProfilesByIdsMap(
      userIds,
    );

    return rows.map((row) {
      final userId = row['user_id'] as String?;
      final profile = userId != null ? profilesById[userId] : null;
      final first = (profile?['first_name'] as String?)?.trim() ?? '';
      final last = (profile?['last_name'] as String?)?.trim() ?? '';
      final fullName = '$first $last'.trim();
      return {
        ...row,
        'profiles': profile == null
            ? null
            : {
                ...profile,
                'full_name': fullName.isNotEmpty
                    ? fullName
                    : (profile['username'] as String?),
                'avatar_url': profile['avatar_url'],
              },
      };
    }).toList();
  }
}
