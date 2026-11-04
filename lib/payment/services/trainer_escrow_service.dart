import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/core/backend_client.dart';

/// وضعیت‌های چرخه عمر درآمد مربی (Escrow)
enum TrainerEarningsEscrowStatus {
  inPlatform,
  editWindow,
  hold,
  withdrawable,
  frozen,
  paidOut;

  String get dbValue {
    switch (this) {
      case TrainerEarningsEscrowStatus.inPlatform:
        return 'in_platform';
      case TrainerEarningsEscrowStatus.editWindow:
        return 'edit_window';
      case TrainerEarningsEscrowStatus.hold:
        return 'hold';
      case TrainerEarningsEscrowStatus.withdrawable:
        return 'withdrawable';
      case TrainerEarningsEscrowStatus.frozen:
        return 'frozen';
      case TrainerEarningsEscrowStatus.paidOut:
        return 'paid_out';
    }
  }

  static TrainerEarningsEscrowStatus? fromDb(String? value) {
    switch (value) {
      case 'in_platform':
        return TrainerEarningsEscrowStatus.inPlatform;
      case 'edit_window':
        return TrainerEarningsEscrowStatus.editWindow;
      case 'hold':
        return TrainerEarningsEscrowStatus.hold;
      case 'withdrawable':
        return TrainerEarningsEscrowStatus.withdrawable;
      case 'frozen':
        return TrainerEarningsEscrowStatus.frozen;
      case 'paid_out':
        return TrainerEarningsEscrowStatus.paidOut;
      default:
        return null;
    }
  }

  String get labelFa {
    switch (this) {
      case TrainerEarningsEscrowStatus.inPlatform:
        return 'در اختیار پلتفرم';
      case TrainerEarningsEscrowStatus.editWindow:
        return 'فرصت ادیت برنامه';
      case TrainerEarningsEscrowStatus.hold:
        return 'در انتظار آزادسازی';
      case TrainerEarningsEscrowStatus.withdrawable:
        return 'قابل برداشت';
      case TrainerEarningsEscrowStatus.frozen:
        return 'مسدود شده';
      case TrainerEarningsEscrowStatus.paidOut:
        return 'پرداخت شده';
    }
  }
}

/// سرویس مرکزی Escrow درآمد مربی
///
/// روال:
/// 1. پرداخت شاگرد → کمیسیون ثبت، سهم مربی در escrow (مربی نمی‌بیند)
/// 2. ارسال برنامه → ۳ روز فرصت ادیت (مربی هنوز نمی‌بیند)
/// 3. پایان فرصت ادیت → hold_days شروع، مربی «در انتظار» می‌بیند
/// 4. پایان hold → قابل برداشت
class TrainerEscrowService {
  factory TrainerEscrowService() => _instance;
  TrainerEscrowService._internal();
  static final TrainerEscrowService _instance =
      TrainerEscrowService._internal();

  final BackendClient _client = GymBackend.instance.client;

  static const int defaultEditWindowDays = 3;

  /// ثبت escrow هنگام پرداخت موفق
  Future<void> recordPaymentEscrow({
    required String subscriptionId,
    required String trainerId,
    required String transactionId,
    required int finalAmountRial,
  }) async {
    if (!await FinanceApi.completed(transactionId))
      throw StateError('Payment not fulfilled');
  }

  /// هنگام ارسال برنامه توسط مربی
  Future<void> onProgramSent({
    required String subscriptionId,
    required DateTime sentAt,
    DateTime? editableUntil,
  }) async {
    final row = await _client
        .from('trainer_subscriptions')
        .select()
        .eq('id', subscriptionId)
        .single();
    if (row['program_registration_date'] == null)
      throw StateError('Program must be delivered through the server');
  }

  /// به‌روزرسانی وضعیت escrow بر اساس زمان فعلی
  Future<void> refreshEscrowStatuses({String? subscriptionId}) async {
    await FinanceApi.post('escrow/refresh', {
      if (subscriptionId != null) 'subscriptionId': subscriptionId,
    });
  }

  /// موجودی قابل مشاهده برای مربی (فقط hold + withdrawable)
  Future<Map<String, dynamic>> getTrainerVisibleBalances(
    String trainerId,
  ) async {
    return FinanceApi.get('earnings/$trainerId');
  }

  /// محاسبه مبلغ قابل برداشت
  Future<int> getWithdrawableAmount(String trainerId) async {
    final balances = await getTrainerVisibleBalances(trainerId);
    return balances['withdrawable'] as int? ?? 0;
  }

  /// آیا مربی مجاز به درخواست برداشت است؟
  Future<Map<String, dynamic>> checkPayoutAllowed(String trainerId) async {
    final row = await FinanceApi.get('earnings/$trainerId');
    return {
      'allowed': row['payout_blocked'] != true,
      'reason': row['payout_block_reason'],
      'error': row['payout_block_reason'],
      'withdrawable': row['withdrawable'],
    };
  }

  // ==================== ادمین ====================

  Future<Map<String, dynamic>> getAdminEscrowOverview({
    DateTime? startDate,
    DateTime? endDate,
    String? trainerId,
    String? statusFilter,
  }) async {
    return FinanceApi.get(
      'escrow/overview',
      query: {
        if (startDate != null) 'start_date': startDate.toIso8601String(),
        if (endDate != null) 'end_date': endDate.toIso8601String(),
        if (trainerId != null) 'trainer_id': trainerId,
        if (statusFilter != null && statusFilter.isNotEmpty)
          'status': statusFilter,
      },
    );
  }

  Future<Map<String, dynamic>> freezeEarnings({
    required String subscriptionId,
    required String reason,
  }) async {
    return FinanceApi.post('trainer-purchases/$subscriptionId/escrow', {
      'action': 'freeze',
      'reason': reason,
    });
  }

  Future<Map<String, dynamic>> unfreezeEarnings({
    required String subscriptionId,
  }) async {
    return FinanceApi.post('trainer-purchases/$subscriptionId/escrow', {
      'action': 'unfreeze',
      'reason': 'Admin unfreeze',
    });
  }

  Future<Map<String, dynamic>> earlyReleaseEarnings({
    required String subscriptionId,
    String? reason,
  }) async {
    return FinanceApi.post('trainer-purchases/$subscriptionId/escrow', {
      'action': 'release',
      'reason': reason ?? 'Admin early release',
    });
  }

  Future<Map<String, dynamic>> blockTrainerPayout({
    required String trainerId,
    required String reason,
  }) async {
    return FinanceApi.post('earnings/$trainerId/block', {
      'blocked': true,
      'reason': reason,
    });
  }

  Future<Map<String, dynamic>> unblockTrainerPayout({
    required String trainerId,
  }) async {
    return FinanceApi.post('earnings/$trainerId/block', {
      'blocked': false,
      'reason': 'Admin unblock',
    });
  }
}
