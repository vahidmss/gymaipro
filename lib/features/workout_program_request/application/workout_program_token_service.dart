import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/ai/entitlement/coach_subscription_plan.dart';
import 'package:gymaipro/payment/services/ai_program_access.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/core/backend_client.dart';

/// دسترسی ساخت برنامه: با پاس فعال (خرید برنامه AI) آزاد است.
///
/// موجودی توکن فقط برای سازگاری با دادهٔ قدیمی نگه داشته می‌شود و دیگر
/// مسیر ساخت را برای کاربر دارای پاس فعال مسدود نمی‌کند.
class WorkoutProgramTokenService {
  factory WorkoutProgramTokenService() => _instance;
  WorkoutProgramTokenService._internal();
  static final WorkoutProgramTokenService _instance =
      WorkoutProgramTokenService._internal();

  static const String featureName = 'workout_program_generation';
  static const String balanceUsageType = 'token_balance';
  static const String bootstrapUsageType = 'token_bootstrap';
  static const int tokensPerPurchase = 1;

  final BackendClient _client = GymBackend.instance.client;
  final AiProgramAccess _aiAccess = AiProgramAccess();

  Future<int> remainingTokens({String? userId}) async {
    final uid = await _resolveUserId(userId);
    if (uid == null || uid != _client.auth.currentUser?.id) return 0;
    try {
      return ((await FinanceApi.get('features/status'))['token_balance'] as num)
          .toInt();
    } catch (_) {
      return 0;
    }
  }

  /// سازگاری با خرید موفق — دیگر برای دسترسی لازم نیست.

  /// فقط دیباگ: موجودی توکن ساخت برنامه را صفر می‌کند.
  Future<void> clearTokensForDebug({String? userId}) async {
    if (!kDebugMode) return;
    await FinanceApi.post('features/reset', {
      'feature': featureName,
      if (userId != null) 'userId': userId,
    });
  }

  /// No-op موفق وقتی پاس فعال است؛ در غیر این صورت موجودی قدیمی را کم می‌کند.
  Future<bool> consumeToken({String? userId}) async {
    final uid = await _resolveUserId(userId);
    if (uid == null || uid != _client.auth.currentUser?.id) return false;
    final result = await FinanceApi.command('features/consume', {
      'feature': featureName,
    });
    return result['success'] == true;
  }

  Future<WorkoutProgramAccess> checkAccess({String? userId}) async {
    final uid = await _resolveUserId(userId);
    if (uid == null) {
      return const WorkoutProgramAccess(
        canBuild: false,
        reason: WorkoutProgramAccessReason.notLoggedIn,
        remainingTokens: 0,
        plan: CoachSubscriptionPlan.free,
        message: 'برای ساخت برنامه ابتدا وارد حساب شو.',
      );
    }

    final snapshot = await _aiAccess.load(userId: uid);
    if (!snapshot.hasPaidAccess) {
      return const WorkoutProgramAccess(
        canBuild: false,
        reason: WorkoutProgramAccessReason.needsSubscription,
        remainingTokens: 0,
        plan: CoachSubscriptionPlan.free,
        message:
            'سوال‌ها رایگان است؛ برای ساخت برنامه با زدن «بساز»، '
            'هزینه برنامه مربی هوشمند گرفته می‌شود. '
            'اعتبار دوره از وقتی برنامه‌ات آماده شود شروع می‌شود.',
      );
    }

    final tokens = await remainingTokens(userId: uid);
    return WorkoutProgramAccess(
      canBuild: true,
      reason: WorkoutProgramAccessReason.ok,
      remainingTokens: tokens,
      plan: snapshot.plan,
      daysRemaining: snapshot.daysRemaining,
      entitlementStarted: snapshot.hasPass,
    );
  }

  /// مشترکین قبلی که پلن دارند ولی هنوز ردیف توکن ندارند → یک‌بار ۱ توکن

  Future<String?> _resolveUserId(String? userId) async {
    if (userId != null && userId.trim().isNotEmpty) return userId;
    return AuthHelper.getCurrentUserId();
  }
}

enum WorkoutProgramAccessReason { ok, notLoggedIn, needsSubscription, noTokens }

class WorkoutProgramAccess {
  const WorkoutProgramAccess({
    required this.canBuild,
    required this.reason,
    required this.remainingTokens,
    required this.plan,
    this.message,
    this.daysRemaining = 0,
    this.entitlementStarted = false,
  });

  final bool canBuild;
  final WorkoutProgramAccessReason reason;
  final int remainingTokens;
  final CoachSubscriptionPlan plan;
  final String? message;
  final int daysRemaining;

  /// True when the paid period clock has started (program delivered).
  final bool entitlementStarted;
}
