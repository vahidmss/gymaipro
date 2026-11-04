import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/payment/services/finance_api.dart';

class PaymentSessionService {
  factory PaymentSessionService() => _instance;
  PaymentSessionService._internal();
  static final _instance = PaymentSessionService._internal();
  BackendClient get _client => GymBackend.instance.client;
  Future<String?> createPaymentSession({
    required int amount,
    int? expirationMinutes,
    Map<String, dynamic>? metadata,
  }) async {
    final result = await FinanceApi.checkout({
      'kind': 'WALLET_TOPUP',
      'amountRial': amount,
      'paymentMethod': 'direct',
    });
    if (result['success'] != true)
      throw BackendException(
        result['error']?.toString() ?? 'Payment unavailable',
      );
    return result['transaction_id'] as String?;
  }

  Future<Map<String, dynamic>?> getSessionStatus(String sessionId) =>
      FinanceApi.get('orders/$sessionId');
  Future<bool> updateSessionStatus({
    required String sessionId,
    required String status,
    String? gateway,
    String? gatewayRef,
    Map<String, dynamic>? metadata,
  }) async {
    final result = status == 'cancelled'
        ? await FinanceApi.post('orders/$sessionId/cancel', {})
        : await FinanceApi.verify(sessionId, trackId: gatewayRef);
    return result['status'] == status;
  }

  Future<List<Map<String, dynamic>>> getUserSessions({
    int limit = 20,
    int offset = 0,
    String? status,
  }) async {
    final q = _client
        .from('payment_sessions')
        .select()
        .eq('user_id', _client.auth.currentUser?.id);
    if (status != null) q.eq('status', status);
    return q
        .order('created_at', ascending: false)
        .range(offset, offset + limit - 1);
  }

  Future<bool> cleanupExpiredSessions() async {
    await FinanceApi.post('maintenance/expire-orders', {});
    return true;
  }

  Future<List<Map<String, dynamic>>> getPendingSessions() =>
      getUserSessions(status: 'pending');
  Future<List<Map<String, dynamic>>> getCompletedSessions() =>
      getUserSessions(status: 'completed');
  Future<List<Map<String, dynamic>>> getFailedSessions() =>
      getUserSessions(status: 'failed');
}
