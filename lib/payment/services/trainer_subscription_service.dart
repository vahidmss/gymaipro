import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/payment/models/trainer_subscription.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت اشتراک‌های مربی
class TrainerSubscriptionService {
  factory TrainerSubscriptionService() => _instance;
  TrainerSubscriptionService._internal();
  static final TrainerSubscriptionService _instance =
      TrainerSubscriptionService._internal();

  final BackendClient _client = GymBackend.instance.client;

  /// ایجاد اشتراک جدید
  Future<TrainerSubscription?> createSubscription({
    required String userId,
    required String trainerId,
    required TrainerServiceType serviceType,
    required int originalAmount,
    required int finalAmount,
    String? discountCode,
    double? discountPercentage,
    String? paymentTransactionId,
    Map<String, dynamic>? metadata,
  }) async {
    if (paymentTransactionId == null)
      throw StateError('A server receipt is required');
    final receipt = await FinanceApi.get('orders/$paymentTransactionId');
    if (receipt['status'] != 'completed' || receipt['subscription_id'] == null)
      return null;
    return getSubscription(receipt['subscription_id'] as String);
  }

  /// دریافت اشتراک بر اساس شناسه
  Future<TrainerSubscription?> getSubscription(String id) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select()
          .eq('id', id)
          .maybeSingle();

      if (response != null) {
        return TrainerSubscription.fromJson(response);
      }
      return null;
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت اشتراک: $e');
      }
      return null;
    }
  }

  /// دریافت اشتراک‌های کاربر
  Future<List<TrainerSubscription>> getUserSubscriptions(String userId) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) =>
                TrainerSubscription.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت اشتراک‌های کاربر: $e');
      }
      return [];
    }
  }

  /// دریافت اشتراک‌های مربی
  Future<List<TrainerSubscription>> getTrainerSubscriptions(
    String trainerId,
  ) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select()
          .eq('trainer_id', trainerId)
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map(
            (json) =>
                TrainerSubscription.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت اشتراک‌های مربی: $e');
      }
      return [];
    }
  }

  /// به‌روزرسانی وضعیت اشتراک
  Future<bool> updateSubscriptionStatus(
    String id,
    TrainerSubscriptionStatus status, {
    DateTime? programRegistrationDate,
    DateTime? firstUsageDate,
    ProgramStatus? programStatus,
    Map<String, dynamic>? metadata,
  }) async {
    final action = firstUsageDate != null
        ? 'first_usage'
        : programStatus == ProgramStatus.completed
        ? 'complete'
        : status == TrainerSubscriptionStatus.active
        ? 'accept'
        : status == TrainerSubscriptionStatus.cancelled
        ? 'cancel'
        : null;
    if (action == null)
      throw StateError('Financial status is managed by the server');
    await FinanceApi.post('trainer-purchases/$id/action', {
      'action': action,
      if (metadata?['reason'] != null) 'reason': metadata!['reason'],
    });
    return true;
  }

  /// لغو اشتراک
  Future<bool> cancelSubscription(String id, {String? reason}) async {
    await FinanceApi.post('trainer-purchases/$id/action', {
      'action': 'cancel',
      if (reason != null) 'reason': reason,
    });
    return true;
  }

  /// بررسی وجود اشتراک فعال
  Future<bool> hasActiveSubscription(
    String userId,
    String trainerId,
    TrainerServiceType serviceType,
  ) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select('id, status, expiry_date')
          .eq('user_id', userId)
          .eq('trainer_id', trainerId)
          .eq('service_type', serviceType.toString().split('.').last)
          .inFilter('status', ['paid', 'active']);

      if (response.isNotEmpty) {
        for (final subscription in response) {
          final expiryDate = DateTime.parse(
            subscription['expiry_date'] as String,
          );
          if (DateTime.now().isBefore(expiryDate)) {
            return true;
          }
        }
      }

      return false;
    } catch (e) {
      if (kDebugMode) {
        print('خطا در بررسی اشتراک فعال: $e');
      }
      return false;
    }
  }

  /// دریافت آمار اشتراک‌های مربی
  Future<Map<String, dynamic>> getTrainerStats(String trainerId) async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select('status, service_type, created_at')
          .eq('trainer_id', trainerId);

      final stats = <String, dynamic>{
        'total_subscriptions': response.length,
        'active_subscriptions': 0,
        'completed_subscriptions': 0,
        'pending_subscriptions': 0,
        'cancelled_subscriptions': 0,
        'total_revenue': 0,
        'service_breakdown': <String, int>{},
      };

      for (final subscription in response) {
        final status = subscription['status'] as String;
        final serviceType = subscription['service_type'] as String;

        // شمارش وضعیت‌ها
        switch (status) {
          case 'active':
            stats['active_subscriptions']++;
          case 'completed':
            stats['completed_subscriptions']++;
          case 'pending':
            stats['pending_subscriptions']++;
          case 'cancelled':
            stats['cancelled_subscriptions']++;
        }

        // شمارش نوع خدمات
        stats['service_breakdown'][serviceType] =
            (stats['service_breakdown'][serviceType] ?? 0) + 1;
      }

      return stats;
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت آمار مربی: $e');
      }
      return {};
    }
  }

  /// دریافت اشتراک‌های منقضی شده
  Future<List<TrainerSubscription>> getExpiredSubscriptions() async {
    try {
      final response = await _client
          .from('trainer_subscriptions')
          .select()
          .lt('expiry_date', DateTime.now().toIso8601String())
          .inFilter('status', ['paid', 'active']);

      return (response as List<dynamic>)
          .map(
            (json) =>
                TrainerSubscription.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت اشتراک‌های منقضی: $e');
      }
      return [];
    }
  }

  /// تمدید اشتراک

  /// حذف اشتراک
  Future<bool> deleteSubscription(String id) async {
    return cancelSubscription(id);
  }

  /// جستجوی اشتراک‌ها
  Future<List<TrainerSubscription>> searchSubscriptions({
    String? userId,
    String? trainerId,
    TrainerServiceType? serviceType,
    TrainerSubscriptionStatus? status,
    DateTime? fromDate,
    DateTime? toDate,
    int? limit,
  }) async {
    try {
      final base = _client.from('trainer_subscriptions').select();
      var filter = base;

      if (userId != null) {
        filter = filter.eq('user_id', userId);
      }

      if (trainerId != null) {
        filter = filter.eq('trainer_id', trainerId);
      }

      if (serviceType != null) {
        filter = filter.eq(
          'service_type',
          serviceType.toString().split('.').last,
        );
      }

      if (status != null) {
        filter = filter.eq('status', status.toString().split('.').last);
      }

      if (fromDate != null) {
        filter = filter.gte('created_at', fromDate.toIso8601String());
      }

      if (toDate != null) {
        filter = filter.lte('created_at', toDate.toIso8601String());
      }

      final ordered = filter.order('created_at', ascending: false);

      final response = await (limit != null ? ordered.limit(limit) : ordered);

      return (response as List<dynamic>)
          .map(
            (json) =>
                TrainerSubscription.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('خطا در جستجوی اشتراک‌ها: $e');
      }
      return [];
    }
  }
}
