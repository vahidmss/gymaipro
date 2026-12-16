import 'package:gymaipro/notification/push_notification_policy.dart';
import 'package:gymaipro/core/backend_client.dart';

/// Gated wrapper for Edge Function push delivery.
class NotificationPushInvoker {
  NotificationPushInvoker._();

  static Future<bool> sendNotifications({
    required BackendClient client,
    required Map<String, dynamic> body,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    if (!PushNotificationPolicy.shouldAttemptServerPush) {
      return false;
    }

    try {
      final response = await client.functions
          .invoke('send-notifications', body: body)
          .timeout(timeout);
      return response.error == null &&
          response.status >= 200 &&
          response.status < 300;
    } catch (_) {
      return false;
    }
  }
}
