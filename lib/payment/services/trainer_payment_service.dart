import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/payment/models/payment_transaction.dart';
import 'package:gymaipro/payment/models/trainer_subscription.dart';
import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/payment/services/program_renewal_service.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';

class TrainerPaymentService {
  factory TrainerPaymentService() => _instance;
  TrainerPaymentService._internal();
  static final _instance = TrainerPaymentService._internal();
  BackendClient get _client => GymBackend.instance.client;

  Future<Map<String, dynamic>> processProgramRenewal({
    required ProgramRenewalQuote quote,
    required String paymentMethod,
    String? userPhone,
    String? userEmail,
  }) async {
    final result = await FinanceApi.checkout({
      'kind': 'PROGRAM_RENEWAL',
      'programId': quote.programId,
      'paymentMethod': paymentMethod,
      'expectedAmountRial': quote.renewPriceRial,
    });
    if (result['status'] == 'completed')
      await WalletService().refreshUserWallet();
    return result;
  }

  Future<Map<String, dynamic>> processTrainerSubscriptionPurchase({
    required String userId,
    required String trainerId,
    required TrainerServiceType serviceType,
    required int originalAmount,
    required String paymentMethod,
    String? discountCode,
    String? userPhone,
    String? userEmail,
    Map<String, dynamic>? metadata,
  }) async {
    if (_client.auth.currentUser?.id != userId)
      return {'success': false, 'error': 'UNAUTHENTICATED'};
    final result = await FinanceApi.checkout({
      'kind': 'TRAINER_SERVICE',
      'trainerId': trainerId,
      'serviceType': serviceType.name,
      'expectedOriginalAmountRial': originalAmount,
      'paymentMethod': paymentMethod,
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
  Future<Map<String, dynamic>> cancelTransaction(String transactionId) =>
      FinanceApi.post('orders/$transactionId/cancel', {});
  Future<Map<String, dynamic>?> getTransactionStatus(
    String transactionId,
  ) async {
    final row = await _client
        .from('payment_transactions')
        .select()
        .eq('id', transactionId)
        .maybeSingle();
    if (row == null) return null;
    return {'success': true, 'transaction': row, 'status': row['status']};
  }

  Future<List<PaymentTransaction>> getUserPaymentHistory(String userId) async {
    final rows = await _client
        .from('payment_transactions')
        .select()
        .eq('user_id', userId)
        .eq('type', 'trainerService')
        .order('created_at', ascending: false);
    return rows.map(PaymentTransaction.fromJson).toList();
  }

  Future<Map<String, dynamic>> getTrainerPaymentStats(String trainerId) =>
      FinanceApi.get('earnings/$trainerId');
}
