import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';
import 'package:gymaipro/core/backend_client.dart';

/// قواعد تمدید برنامه مربی (الهام از Trainerize / ClassPass / اپ‌های کوچینگ):
/// - فقط برنامهٔ ارسال‌شدهٔ مربی (نه برنامهٔ مبتدی رایگان)
/// - قیمت = ۵۰٪ قیمت اصلی آخرین خرید همان مربی+تمرین؛ در غیر این صورت ۵۰٪ نرخ فعلی مربی
/// - مدت = ۳۳ روز از max(الان، انقضای فعلی) — همان پنجرهٔ تحویل برنامه
/// - اشتراک مربی هم ۳۰ روز از max(الان، انقضای اشتراک) تمدید/فعال می‌شود
/// - محتوای برنامه عوض نمی‌شود؛ فقط دسترسی باز می‌ماند (وفاداری به همان مربی)
class ProgramRenewalQuote {
  const ProgramRenewalQuote({
    required this.programId,
    required this.userId,
    required this.trainerId,
    required this.programName,
    required this.trainerName,
    required this.fullPriceRial,
    required this.renewPriceRial,
    required this.currentExpiry,
    required this.newExpiry,
    this.subscriptionId,
  });

  final String programId;
  final String userId;
  final String trainerId;
  final String programName;
  final String trainerName;
  final int fullPriceRial;
  final int renewPriceRial;
  final DateTime currentExpiry;
  final DateTime newExpiry;
  final String? subscriptionId;

  String get renewPriceLabel => PaymentConstants.formatAmount(renewPriceRial);
  String get fullPriceLabel => PaymentConstants.formatAmount(fullPriceRial);
  int get savingsRial => fullPriceRial - renewPriceRial;
}

class ProgramRenewalService {
  factory ProgramRenewalService() => _instance;
  ProgramRenewalService._internal();
  static final ProgramRenewalService _instance =
      ProgramRenewalService._internal();

  static const String metadataKind = 'program_renewal';
  static const double renewFactor = 0.5;
  static const int programExtensionDays = 33;
  static const int subscriptionExtensionDays = 30;

  /// برآورد قیمت و تاریخ جدید برای تمدید
  Future<ProgramRenewalQuote?> quote({
    required String programId,
    required String userId,
  }) async {
    if (GymBackend.instance.client.auth.currentUser?.id != userId) return null;
    final row = await FinanceApi.post('quote', {
      'kind': 'PROGRAM_RENEWAL',
      'programId': programId,
      'paymentMethod': 'wallet',
    });
    return ProgramRenewalQuote(
      programId: programId,
      userId: userId,
      trainerId: row['trainer_id'] as String,
      programName: row['program_name'] as String,
      trainerName: row['trainer_name'] as String,
      fullPriceRial: (row['full_price_rial'] as num).toInt(),
      renewPriceRial: (row['final_amount'] as num).toInt(),
      currentExpiry: DateTime.parse(row['current_expiry'] as String),
      newExpiry: DateTime.parse(row['new_expiry'] as String),
    );
  }

  /// بعد از پرداخت موفق: تمدید برنامه + اشتراک
  Future<Map<String, dynamic>> fulfill({
    required String programId,
    required String userId,
    required String trainerId,
    required int paidAmount,
    String? paymentTransactionId,
    String? existingSubscriptionId,
  }) async {
    if (paymentTransactionId == null)
      throw StateError('A server receipt is required');
    final row = await FinanceApi.get('orders/$paymentTransactionId');
    if (row['status'] != 'completed' || row['kind'] != 'PROGRAM_RENEWAL')
      throw StateError('Renewal not fulfilled');
    return row;
  }
}
