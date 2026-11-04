import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت ارسال نوتیفیکیشن همگانی
class AdminBroadcastService {
  final BackendClient _backend = GymBackend.instance.client;

  /// ارسال نوتیفیکیشن به همه کاربران (topic: all)
  Future<Map<String, dynamic>> sendToAll({
    required String title,
    required String body,
    Map<String, dynamic>? data,
    String? backgroundColor,
    String? imageUrl,
  }) async {
    return FinanceApi.command('/admin/broadcasts', {
      'target_type': 'all',
      'title': title,
      'body': body,

      'data': {
        ...?data,
        if (backgroundColor != null) 'background_color': backgroundColor,
        if (imageUrl != null) 'image_url': imageUrl,
      },
    });
  }

  /// ارسال نوتیفیکیشن به کاربران غیرفعال 7 روزه
  Future<Map<String, dynamic>> sendToInactiveUsers({
    required String title,
    required String body,
    Map<String, dynamic>? data,
    String? backgroundColor,
    String? imageUrl,
  }) async {
    return FinanceApi.command('/admin/broadcasts', {
      'target_type': 'inactive_7d',
      'title': title,
      'body': body,

      'data': {
        ...?data,
        if (backgroundColor != null) 'background_color': backgroundColor,
        if (imageUrl != null) 'image_url': imageUrl,
      },
    });
  }

  /// ارسال نوتیفیکیشن به تاپیک خاص
  Future<Map<String, dynamic>> sendToTopic({
    required String topic,
    required String title,
    required String body,
    Map<String, dynamic>? data,
    String? backgroundColor,
    String? imageUrl,
  }) async {
    return FinanceApi.command('/admin/broadcasts', {
      'target_type': 'topic',
      'title': title,
      'body': body,
      'topic': topic,
      'data': {
        ...?data,
        if (backgroundColor != null) 'background_color': backgroundColor,
        if (imageUrl != null) 'image_url': imageUrl,
      },
    });
  }

  /// دریافت تاریخچه ارسال‌ها
  Future<List<Map<String, dynamic>>> getBroadcastHistory({
    int limit = 50,
  }) async {
    try {
      final response = await _backend
          .from('notification_broadcast_requests')
          .select()
          .order('created_at', ascending: false)
          .limit(limit);

      return (response as List<dynamic>)
          .map((e) => e as Map<String, dynamic>)
          .toList();
    } catch (e) {
      debugPrint('Error in getBroadcastHistory: $e');
      return [];
    }
  }

  /// دریافت جزئیات یک ارسال
  Future<Map<String, dynamic>?> getBroadcastDetails(String requestId) async {
    try {
      final response = await _backend
          .from('notification_broadcast_requests')
          .select()
          .eq('id', requestId)
          .maybeSingle();

      return response;
    } catch (e) {
      debugPrint('Error in getBroadcastDetails: $e');
      return null;
    }
  }
}
