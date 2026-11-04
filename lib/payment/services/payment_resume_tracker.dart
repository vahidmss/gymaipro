import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/payment/services/payment_session_service.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tracks an in-flight wallet top-up and polls session status when the app resumes.
class PaymentResumeTracker {
  PaymentResumeTracker._();
  static final PaymentResumeTracker instance = PaymentResumeTracker._();

  final PaymentSessionService _sessions = PaymentSessionService();
  final WalletService _walletService = WalletService();

  String? pendingSessionId;
  String? _owner;
  static const _keyPrefix = 'wallet_pending_session_';
  void Function(PaymentResumeResult result)? onResult;

  Future<void> track(
    String sessionId, {
    void Function(PaymentResumeResult)? callback,
  }) async {
    final owner = GymBackend.instance.client.auth.currentUser?.id;
    if (owner == null) return;
    _owner = owner;
    pendingSessionId = sessionId;
    onResult = callback;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_keyPrefix$owner', sessionId);
  }

  Future<void> clear() async {
    final owner = _owner;
    _owner = null;
    pendingSessionId = null;
    onResult = null;
    if (owner != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_keyPrefix$owner');
    }
  }

  Future<PaymentResumeResult?> pollIfPending() async {
    final owner = GymBackend.instance.client.auth.currentUser?.id;
    if (owner == null) return null;
    if (_owner != owner || pendingSessionId == null) {
      final prefs = await SharedPreferences.getInstance();
      if (GymBackend.instance.client.auth.currentUser?.id != owner) return null;
      if (_owner != owner) onResult = null;
      _owner = owner;
      pendingSessionId = prefs.getString('$_keyPrefix$owner');
    }
    final sessionId = pendingSessionId;
    if (sessionId == null) return null;

    try {
      var session = await _sessions.getSessionStatus(sessionId);
      if (session?['status'] == 'pending' && session?['trackId'] != null) {
        final verified = await FinanceApi.verify(sessionId);
        if (verified['status'] == 'completed' ||
            verified['status'] == 'refunded')
          session = verified;
      }
      if (session == null) return null;
      if (GymBackend.instance.client.auth.currentUser?.id != owner ||
          _owner != owner ||
          pendingSessionId != sessionId)
        return null;

      final status = (session['status'] as String?)?.toLowerCase() ?? '';
      if (status == 'completed') {
        await _walletService.refreshUserWallet();
        if (GymBackend.instance.client.auth.currentUser?.id != owner ||
            _owner != owner ||
            pendingSessionId != sessionId)
          return null;
        const result = PaymentResumeResult.success;
        onResult?.call(result);
        await clear();
        return result;
      }
      if (status == 'failed' || status == 'cancelled' || status == 'refunded') {
        const result = PaymentResumeResult.failed;
        onResult?.call(result);
        await clear();
        return result;
      }
    } catch (e) {
      if (kDebugMode) {
        print('PaymentResumeTracker poll error: $e');
      }
    }
    return null;
  }
}

enum PaymentResumeResult { success, failed }
