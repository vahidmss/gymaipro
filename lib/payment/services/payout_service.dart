import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/payment/models/payout_request.dart';
import 'package:gymaipro/payment/services/trainer_escrow_service.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت درخواست‌های برداشت
class PayoutService {
  factory PayoutService() => _instance;
  PayoutService._internal();
  static final PayoutService _instance = PayoutService._internal();

  final BackendClient _client = GymBackend.instance.client;
  final TrainerEscrowService _escrowService = TrainerEscrowService();

  /// ایجاد درخواست برداشت
  Future<Map<String, dynamic>> createPayoutRequest({
    required int amount,
    required String cardNumber,
    required String cardOwnerName,
    String? bankName,
  }) async {
    return FinanceApi.command('payouts', {
      'amount': amount,
      'card_number': cardNumber,
      'card_owner_name': cardOwnerName,
      if (bankName != null) 'bank_name': bankName,
    });
  }

  /// دریافت درخواست‌های مربی
  Future<List<PayoutRequest>> getTrainerPayoutRequests(String trainerId) async {
    try {
      final response = await _client
          .from('payout_requests')
          .select()
          .eq('trainer_id', trainerId)
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map((json) => PayoutRequest.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت درخواست‌های برداشت: $e');
      }
      return [];
    }
  }

  /// دریافت تمام درخواست‌ها (برای ادمین)
  Future<List<PayoutRequest>> getAllPayoutRequests({
    PayoutRequestStatus? status,
    int? limit,
  }) async {
    try {
      var query = _client.from('payout_requests').select();

      if (status != null) {
        query = query.eq('status', status.toString().split('.').last);
      }

      final orderedQuery = query.order('created_at', ascending: false);

      final response = limit != null
          ? await orderedQuery.limit(limit)
          : await orderedQuery;

      return (response as List<dynamic>)
          .map((json) => PayoutRequest.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('خطا در دریافت درخواست‌های برداشت: $e');
      }
      return [];
    }
  }

  /// تایید درخواست برداشت (توسط ادمین)
  Future<Map<String, dynamic>> approvePayoutRequest({
    required String requestId,
    int? penaltyAmount,
    String? penaltyReason,
    String? adminNotes,
  }) async {
    return FinanceApi.post('payouts/$requestId/action', {
      'action': 'approve',
      'penalty_amount': penaltyAmount ?? 0,
      if (penaltyReason != null) 'penalty_reason': penaltyReason,
      if (adminNotes != null) 'admin_notes': adminNotes,
    });
  }

  /// رد درخواست برداشت (توسط ادمین)
  Future<Map<String, dynamic>> rejectPayoutRequest({
    required String requestId,
    required String reason,
  }) async {
    return FinanceApi.post('payouts/$requestId/action', {
      'action': 'reject',
      'reason': reason,
    });
  }

  /// تکمیل پرداخت (توسط ادمین)
  Future<Map<String, dynamic>> completePayout({
    required String requestId,
    required String reference,
  }) async {
    return FinanceApi.post('payouts/$requestId/action', {
      'action': 'complete',
      'reference': reference,
    });
  }

  /// محاسبه موجودی قابل برداشت مربی (Escrow)
  Future<int> getTrainerWithdrawable(String trainerId) async {
    return _escrowService.getWithdrawableAmount(trainerId);
  }

  /// به‌روزرسانی trainer_withdrawable در کیف پول
  Future<bool> updateTrainerWithdrawable(String trainerId) async {
    await FinanceApi.get('earnings/$trainerId');
    return true;
  }

  Future<Map<String, dynamic>> transferEarningsToPersonalWallet({
    required String trainerId,
    required int amount,
  }) async {
    if (_client.auth.currentUser?.id != trainerId)
      throw StateError('Not the signed-in trainer');
    return FinanceApi.command('earnings/transfer', {'amount': amount});
  }
}
