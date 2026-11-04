import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت محدودیت استفاده از تحلیل پیشرفت
class ProgressAnalysisLimitService {
  static const int _maxFreeUsage = 3; // حداکثر 3 بار استفاده رایگان
  static const String _featureName = 'progress_analysis';

  final BackendClient _backend = GymBackend.instance.client;

  /// بررسی امکان استفاده از تحلیل پیشرفت
  Future<ProgressAnalysisLimitResult> canUseAnalysis() async {
    final user = _backend.auth.currentUser;
    if (user == null)
      return const ProgressAnalysisLimitResult(
        canUse: false,
        remainingFree: 0,
        reason: ProgressAnalysisLimitReason.notLoggedIn,
      );
    try {
      final state = await FinanceApi.get('features/status');
      final paid = state['has_pass'] == true;
      final remaining = (state['analysis_remaining'] as num).toInt();
      return ProgressAnalysisLimitResult(
        canUse: paid || remaining > 0,
        remainingFree: remaining,
        hasSubscription: paid,
        reason: !paid && remaining == 0
            ? ProgressAnalysisLimitReason.freeLimitExceeded
            : null,
      );
    } catch (error) {
      return ProgressAnalysisLimitResult(
        canUse: false,
        remainingFree: 0,
        message: FinanceApi.message(error),
      );
    }
  }

  /// ثبت استفاده از تحلیل
  Future<void> recordUsage({required String requestKey}) async {
    final result = await FinanceApi.post('features/consume', {
      'feature': _featureName,
      'requestKey': requestKey,
    });
    if (result['success'] != true)
      throw StateError(result['error']?.toString() ?? 'Usage not recorded');
  }

  /// دریافت آمار استفاده
  Future<ProgressAnalysisLimitStats> getUsageStats() async {
    final state = await FinanceApi.get('features/status');
    return ProgressAnalysisLimitStats(
      freeUsed: (state['analysis_used'] as num).toInt(),
      freeLimit: _maxFreeUsage,
      remainingFree: (state['analysis_remaining'] as num).toInt(),
      hasSubscription: state['has_pass'] == true,
    );
  }

  /// ریست استفاده رایگان (برای تست یا مدیریت)
  Future<void> resetFreeUsage() async {
    await FinanceApi.post('features/reset', {'feature': _featureName});
  }

  /// همگام‌سازی با دیتابیس (upsert)

  /// به‌روزرسانی استفاده در دیتابیس
}

/// نتیجه بررسی محدودیت
class ProgressAnalysisLimitResult {
  const ProgressAnalysisLimitResult({
    required this.canUse,
    required this.remainingFree,
    this.reason,
    this.message,
    this.hasSubscription = false,
  });

  final bool canUse;
  final ProgressAnalysisLimitReason? reason;
  final int remainingFree;
  final String? message;
  final bool hasSubscription;
}

/// دلیل محدودیت
enum ProgressAnalysisLimitReason { notLoggedIn, freeLimitExceeded }

/// آمار استفاده
class ProgressAnalysisLimitStats {
  const ProgressAnalysisLimitStats({
    required this.freeUsed,
    required this.freeLimit,
    required this.remainingFree,
    required this.hasSubscription,
  });

  final int freeUsed;
  final int freeLimit;
  final int remainingFree;
  final bool hasSubscription;

  double get freeUsagePercent => (freeUsed / freeLimit) * 100;
}
