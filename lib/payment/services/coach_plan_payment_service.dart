import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';

class CoachPlanPaymentService {
  factory CoachPlanPaymentService() => _instance;
  CoachPlanPaymentService._internal();
  static final _instance = CoachPlanPaymentService._internal();

  Future<Map<String, dynamic>> purchasePlan({
    required String planId,
    required String paymentMethod,
    String? discountCode,
    int? expectedOriginalAmountRial,
    int? expectedAmountRial,
  }) async {
    final result = await FinanceApi.checkout({
      'kind': 'COACH_PLAN',
      'sku': planId,
      'paymentMethod': paymentMethod,
      if (expectedOriginalAmountRial != null)
        'expectedOriginalAmountRial': expectedOriginalAmountRial,
      if (expectedAmountRial != null) 'expectedAmountRial': expectedAmountRial,
      if (discountCode != null && discountCode.trim().isNotEmpty)
        'discountCode': discountCode.trim(),
    });
    if (result['status'] == 'completed')
      await WalletService().refreshUserWallet();
    return result;
  }

  Future<Map<String, dynamic>> verifyDirectPayment({
    required String transactionId,
    required String trackId,
  }) => FinanceApi.verify(transactionId, trackId: trackId);
}
