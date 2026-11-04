import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/payment/models/subscription.dart';
import 'package:gymaipro/payment/services/finance_api.dart';

class SubscriptionService {
  factory SubscriptionService() => _instance;
  SubscriptionService._internal();
  static final _instance = SubscriptionService._internal();
  BackendClient get _client => GymBackend.instance.client;

  Future<Subscription?> getActiveSubscription() => peekActiveSubscription();
  Future<Subscription?> peekActiveSubscription({String? userId}) async {
    final uid = userId ?? _client.auth.currentUser?.id;
    if (uid == null || uid != _client.auth.currentUser?.id) return null;
    try {
      final row = await _client
          .from('subscriptions')
          .select()
          .eq('user_id', uid)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      if (row == null) return null;
      final sub = Subscription.fromJson(row);
      return sub.isExpired ? null : sub;
    } catch (_) {
      // Access remains unavailable when the server cannot confirm a purchase.
      return null;
    }
  }

  Future<List<Subscription>> getUserSubscriptions() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return [];
    final rows = await _client
        .from('subscriptions')
        .select()
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return rows.map(Subscription.fromJson).toList();
  }

  // Compatibility with older callers: a receipt can only read the grant that
  // checkout already fulfilled. It cannot create or renew another entitlement.
  Future<Subscription?> createAndActivateCoachPlan({
    required SubscriptionType type,
    required int price,
    required int validityDays,
    required String transactionId,
    Map<String, dynamic>? metadata,
  }) async {
    final receipt = await FinanceApi.get('orders/$transactionId');
    final id = receipt['subscription_id'];
    if (receipt['status'] != 'completed' || id == null) return null;
    final row = await _client
        .from('subscriptions')
        .select()
        .eq('id', id)
        .maybeSingle();
    return row == null ? null : Subscription.fromJson(row);
  }

  Future<Subscription?> startCoachPlanEntitlementFromDelivery({
    String? userId,
    String? programId,
    DateTime? deliveredAt,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || userId != null && uid != userId) return null;
    var id = programId;
    if (id == null || id.isEmpty) {
      final row = await _client
          .from('workout_programs')
          .select()
          .eq('user_id', uid)
          .isFilter('trainer_id', null)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();
      id = row?['id'] as String?;
    }
    if (id == null) return null;
    final row = await FinanceApi.post('subscriptions/start', {'programId': id});
    return Subscription.fromJson(row);
  }

  Future<void> repairCoachEntitlementIfProgramExists({
    String? userId,
    String? programId,
    DateTime? deliveredAt,
  }) async {
    final sub = await peekActiveSubscription(userId: userId);
    if (sub != null && !sub.coachEntitlementStarted) {
      await startCoachPlanEntitlementFromDelivery(
        userId: userId,
        programId: programId,
      );
    }
  }

  Future<bool> activateSubscription({
    required String subscriptionId,
    required String transactionId,
  }) async {
    final receipt = await FinanceApi.get('orders/$transactionId');
    return receipt['status'] == 'completed' &&
        receipt['subscription_id'] == subscriptionId;
  }

  Future<bool> renewSubscription({
    required String subscriptionId,
    required String transactionId,
  }) => activateSubscription(
    subscriptionId: subscriptionId,
    transactionId: transactionId,
  );
  Future<bool> cancelSubscription({
    required String subscriptionId,
    required String reason,
  }) async {
    await FinanceApi.post('subscriptions/$subscriptionId/action', {
      'action': 'cancel',
      'reason': reason,
    });
    return true;
  }

  // Expiry is derived from server dates. A device clock cannot alter entitlement.
  Future<bool> hasFeatureAccess({
    required String featureName,
    SubscriptionType? requiredType,
  }) async {
    final sub = await getActiveSubscription();
    if (sub == null ||
        !sub.coachEntitlementStarted ||
        requiredType != null && sub.type != requiredType)
      return false;
    if (featureName == 'trainer_access') {
      final rows = await _client
          .from('trainer_subscriptions')
          .select()
          .eq('user_id', _client.auth.currentUser!.id)
          .eq('status', 'active');
      return rows.isNotEmpty;
    }
    return true;
  }

  Future<Map<String, dynamic>> getSubscriptionStats() async {
    final rows = await getUserSubscriptions();
    final orders = await _client
        .from('payment_transactions')
        .select()
        .eq('type', 'subscription')
        .eq('status', 'completed');
    return {
      'total_subscriptions': rows.length,
      'active_count': rows.where((s) => s.isActive).length,
      'expired_count': rows.where((s) => s.isExpired).length,
      'cancelled_count': rows.where((s) => s.isCancelled).length,
      'total_paid': orders.fold<int>(
        0,
        (n, r) => n + ((r['final_amount'] as num?)?.toInt() ?? 0),
      ),
      'total_renewals': rows.fold<int>(0, (n, r) => n + r.renewalCount),
    };
  }
}
