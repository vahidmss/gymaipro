import 'package:flutter/foundation.dart';
import 'package:gymaipro/features/workout_program_request/application/workout_program_token_service.dart';
import 'package:gymaipro/payment/models/coach_plan_catalog.dart';
import 'package:gymaipro/payment/models/subscription.dart';
import 'package:gymaipro/payment/services/subscription_service.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/payment/services/finance_api.dart';

/// Debug tools use the same server-authorized purchase and cancellation paths.
class DebugPremiumService {
  DebugPremiumService({
    SubscriptionService? subscriptions,
    WorkoutProgramTokenService? tokens,
  }) : _subscriptions = subscriptions ?? SubscriptionService(),
       _tokens = tokens ?? WorkoutProgramTokenService();

  final SubscriptionService _subscriptions;
  final WorkoutProgramTokenService _tokens;

  Future<Subscription?> currentPremium() async {
    assert(kDebugMode, 'DebugPremiumService is debug-only');
    if (!kDebugMode) return null;
    return _subscriptions.peekActiveSubscription();
  }

  /// Grants the single AI program pass for [days] days.
  Future<Subscription> grantPremium({
    String planId = CoachPlanCatalog.coachProId,
    int days = CoachPlanCatalog.defaultValidityDays,
    int programTokens = 1,
  }) async {
    assert(kDebugMode, 'DebugPremiumService is debug-only');
    if (!kDebugMode) {
      throw StateError('Premium grant is only available in debug mode');
    }

    final userId = await AuthHelper.getCurrentUserId();
    if (userId == null) {
      throw StateError('کاربر وارد نشده است');
    }

    final result = await FinanceApi.checkout({
      'kind': 'COACH_PLAN',
      'sku': planId,
      'paymentMethod': 'wallet',
    });
    if (result['status'] != 'completed')
      throw StateError(result['error']?.toString() ?? 'خرید انجام نشد');
    final sub = await _subscriptions.peekActiveSubscription(userId: userId);
    if (sub == null) throw StateError('اشتراک تأییدشده یافت نشد');
    return sub;
  }

  /// Cancels the active coach subscription and clears program tokens.
  Future<void> revokePremium({bool clearTokens = false}) async {
    assert(kDebugMode, 'DebugPremiumService is debug-only');
    if (!kDebugMode) {
      throw StateError('Premium revoke is only available in debug mode');
    }

    final userId = await AuthHelper.getCurrentUserId();
    if (userId == null) {
      throw StateError('کاربر وارد نشده است');
    }

    final active = await _subscriptions.peekActiveSubscription(userId: userId);
    if (active != null) {
      final ok = await _subscriptions.cancelSubscription(
        subscriptionId: active.id,
        reason: 'لغو دیباگ پرمیوم',
      );
      if (!ok) {
        throw StateError('لغو اشتراک از سرور تأیید نشد.');
      }
    }

    if (clearTokens) {
      await _tokens.clearTokensForDebug(userId: userId);
    }

    if (kDebugMode) {
      debugPrint('DEBUG premium: revoked for $userId');
    }
  }
}
