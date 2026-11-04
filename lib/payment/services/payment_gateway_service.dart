import 'package:gymaipro/payment/models/payment_transaction.dart';
import 'package:gymaipro/payment/services/finance_api.dart';

/// The app never contacts a merchant gateway or WordPress directly.
class PaymentGatewayService {
  factory PaymentGatewayService() => _instance;
  PaymentGatewayService._internal();
  static final _instance = PaymentGatewayService._internal();
  Future<Map<String, dynamic>?> requestZibalPayment({
    required int amount,
    required String description,
    required String callbackUrl,
    String? orderId,
    String? mobile,
    Map<String, dynamic>? metadata,
  }) => FinanceApi.checkout({
    'kind': 'WALLET_TOPUP',
    'amountRial': amount,
    'paymentMethod': 'direct',
  });
  Future<Map<String, dynamic>?> verifyZibalPayment({required String trackId}) =>
      FinanceApi.post('verify-track', {'trackId': trackId});
  Future<Map<String, dynamic>?> inquiryZibalPayment({
    required String trackId,
  }) => verifyZibalPayment(trackId: trackId);
  Future<Map<String, dynamic>?> processPayment({
    required PaymentTransaction transaction,
    required PaymentGateway gateway,
    required String callbackUrl,
    String? mobile,
    String? email,
  }) => FinanceApi.checkout({
    'kind': transaction.type == TransactionType.walletCharge
        ? 'WALLET_TOPUP'
        : transaction.type == TransactionType.trainerService
        ? 'TRAINER_SERVICE'
        : 'COACH_PLAN',
    'paymentMethod': gateway == PaymentGateway.wallet ? 'wallet' : 'direct',
    if (transaction.type == TransactionType.walletCharge)
      'amountRial': transaction.amount,
    if (transaction.type == TransactionType.subscription ||
        transaction.type == TransactionType.aiProgram)
      'sku': transaction.metadata?['plan_id'] ?? 'coach_pro',
    if (transaction.type == TransactionType.trainerService) ...{
      'trainerId': transaction.metadata?['trainer_id'],
      'serviceType': transaction.metadata?['service_type'],
    },
    if (transaction.discountCode != null)
      'discountCode': transaction.discountCode,
  });
  Future<Map<String, dynamic>?> verifyPayment({
    required PaymentTransaction transaction,
    required PaymentGateway gateway,
    required String gatewayResponse,
    int? amount,
  }) => FinanceApi.verify(transaction.id, trackId: gatewayResponse);
  void dispose() {}
}
