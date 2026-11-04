import 'package:gymaipro/payment/services/finance_api.dart';

import 'package:flutter/foundation.dart';
import 'package:gymaipro/payment/models/wallet.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت کیف پول
class WalletService {
  factory WalletService() => _instance;
  WalletService._internal();
  static final WalletService _instance = WalletService._internal();

  final BackendClient _client = GymBackend.instance.client;
  Wallet? _cachedWallet;
  String? _cachedWalletUserId;
  DateTime? _cachedWalletAt;
  Future<Wallet?>? _inFlightRefresh;
  static const Duration _walletCacheTtl = Duration(seconds: 30);

  void _invalidateWalletCache() {
    _cachedWallet = null;
    _cachedWalletUserId = null;
    _cachedWalletAt = null;
  }

  /// Called on logout / account switch so the next user never sees old balance.
  void clearCacheForLogout() {
    _invalidateWalletCache();
    _inFlightRefresh = null;
  }

  /// پاک کردن کش و دریافت مجدد موجودی (بعد از شارژ آنلاین)
  Future<Wallet?> refreshUserWallet() async {
    if (_inFlightRefresh != null) {
      return _inFlightRefresh;
    }

    final future = () async {
      _invalidateWalletCache();
      return getUserWallet();
    }();
    _inFlightRefresh = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightRefresh, future)) {
        _inFlightRefresh = null;
      }
    }
  }

  /// در این پروژه، برای بسیاری از جدول‌ها `user_id` به `profiles.id` وصل است (نه `auth.users.id`).
  /// پس برای جلوگیری از خطای FK باید profileId را استفاده کنیم.
  /// اگر پروفایل پیدا نشد، retry می‌کنیم (ممکن است مشکل connection باشد)
  Future<String?> _getEffectiveUserId() async {
    final cachedId = SimpleProfileService.cachedProfileId;
    if (cachedId != null && cachedId.isNotEmpty) return cachedId;

    int retryCount = 0;
    const maxRetries = 3;

    while (retryCount < maxRetries) {
      try {
        final profile = await SimpleProfileService.getCurrentProfile();
        final id = profile?['id'] as String?;
        if (id != null && id.isNotEmpty) return id;

        // اگر پروفایل پیدا نشد و retry باقی مانده، دوباره تلاش می‌کنیم
        if (retryCount < maxRetries - 1) {
          await Future<void>.delayed(
            Duration(milliseconds: 500 * (retryCount + 1)),
          );
          retryCount++;
        } else {
          break;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            'WALLET_SERVICE: Error getting profile (attempt ${retryCount + 1}/$maxRetries): $e',
          );
        }

        // اگر retry باقی مانده، دوباره تلاش می‌کنیم
        if (retryCount < maxRetries - 1) {
          await Future<void>.delayed(
            Duration(milliseconds: 500 * (retryCount + 1)),
          );
          retryCount++;
        } else {
          break;
        }
      }
    }

    // اگر بعد از retry هم پروفایل پیدا نشد، null برمی‌گردانیم
    // (نه authUserId چون constraint به profiles reference می‌کند)
    if (kDebugMode) {
      debugPrint(
        'WALLET_SERVICE: Profile not found after $maxRetries attempts, returning null',
      );
    }
    return null;
  }

  /// دریافت کیف پول کاربر (ایجاد خودکار در صورت عدم وجود)
  Future<Wallet?> getUserWallet() async {
    final userId = await _getEffectiveUserId();
    if (userId == null) return null;
    if (_cachedWallet != null &&
        _cachedWalletUserId == userId &&
        _cachedWalletAt != null &&
        DateTime.now().difference(_cachedWalletAt!) < _walletCacheTtl) {
      return _cachedWallet;
    }
    try {
      final row = await _client
          .from('wallets')
          .select()
          .eq('user_id', userId)
          .single();
      if (_client.auth.currentUser?.id != userId) return null;
      final wallet = Wallet.fromJson(row);
      _cachedWallet = wallet;
      _cachedWalletUserId = userId;
      _cachedWalletAt = DateTime.now();
      return wallet;
    } catch (error) {
      if (kDebugMode)
        debugPrint('Wallet read failed: ${FinanceApi.message(error)}');
      return null;
    }
  }

  Future<Wallet?> createUserWallet() => getUserWallet();

  /// شارژ کیف پول
  Future<bool> chargeWallet({
    required int amount,
    required String transactionId,
    String? description,
    Map<String, dynamic>? metadata,
  }) async {
    final id = transactionId;
    if (id.isEmpty) return false;
    final row = await FinanceApi.get('orders/$id');
    final valid =
        row['status'] == 'completed' &&
        row['amount'] == amount &&
        row['kind'] == 'WALLET_TOPUP';
    if (valid) await refreshUserWallet();
    return valid;
  }

  /// پرداخت از کیف پول
  /// منطق پرداخت:
  /// - مبلغ فقط از [available_balance] (موجودی قابل برداشت) کسر می‌شود.
  /// - همزمان [balance] (کل موجودی) هم به‌همان مقدار کم می‌شود؛
  ///   رابطه: balance = available_balance + blocked_balance
  /// - اگر بعد از کسر، هر کدام از available_balance یا balance منفی شود،
  ///   خطا پرتاب می‌شود (موجودی کافی نیست یا ناسازگاری در دیتا).
  Future<bool> payFromWallet({
    required int amount,
    required String description,
    String? referenceId,
    Map<String, dynamic>? metadata,
  }) async {
    final id = referenceId;
    if (id == null || id.isEmpty) return false;
    final row = await FinanceApi.get('orders/$id');
    final valid =
        row['status'] == 'completed' &&
        row['amount'] == amount &&
        row['payment_method'] == 'wallet';
    if (valid) await refreshUserWallet();
    return valid;
  }

  /// بازگشت وجه به کیف پول
  Future<bool> refundToWallet({
    required int amount,
    required String transactionId,
    String? description,
    Map<String, dynamic>? metadata,
  }) async {
    final id = transactionId;
    if (id.isEmpty) return false;
    final row = await FinanceApi.get('orders/$id');
    final valid = row['status'] == 'refunded' && row['amount'] == amount;
    if (valid) await refreshUserWallet();
    return valid;
  }

  /// اضافه کردن پاداش به کیف پول

  /// مسدود کردن مبلغی از کیف پول

  /// آزاد کردن مبلغ مسدود شده

  /// بارگذاری یک‌جا: کیف پول + تراکنش‌های اخیر (بدون fetch تکراری wallet)
  Future<
    ({
      Wallet? wallet,
      List<WalletTransaction> transactions,
      bool historyUnavailable,
    })
  >
  loadWalletOverview({int limit = 15}) async {
    final wallet = await getUserWallet();
    if (wallet == null) {
      return (
        wallet: null,
        transactions: const <WalletTransaction>[],
        historyUnavailable: true,
      );
    }
    try {
      final transactions = await getWalletTransactionsForWallet(
        wallet.id,
        limit: limit,
        throwOnError: true,
      );
      return (
        wallet: wallet,
        transactions: transactions,
        historyUnavailable: false,
      );
    } catch (_) {
      return (
        wallet: wallet,
        transactions: const <WalletTransaction>[],
        historyUnavailable: true,
      );
    }
  }

  Future<List<WalletTransaction>> getWalletTransactionsForWallet(
    String walletId, {
    int limit = 50,
    int offset = 0,
    WalletTransactionType? type,
    bool throwOnError = false,
  }) async {
    try {
      var query = _client
          .from('wallet_transactions')
          .select()
          .eq('wallet_id', walletId);

      if (type != null) {
        query = query.eq('type', type.toString().split('.').last);
      }

      final raw = await query
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return (raw as List<dynamic>)
          .map<WalletTransaction>(
            (e) => WalletTransaction.fromJson(e as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('خطا در دریافت تراکنش‌های کیف پول: $e');
      }
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// دریافت تاریخچه تراکنش‌های کیف پول
  /// از wallet جاری کاربر (profile-based) استفاده می‌کند تا با RLS و user_id یکسان باشد.
  Future<List<WalletTransaction>> getWalletTransactions({
    int limit = 50,
    int offset = 0,
    WalletTransactionType? type,
    bool throwOnError = false,
  }) async {
    try {
      final wallet = await getUserWallet();
      if (wallet == null) {
        if (throwOnError) throw BackendException('موجودی کیف پول دریافت نشد');
        if (kDebugMode) {
          debugPrint('WALLET_TX: کیف پول یافت نشد (getUserWallet null)');
        }
        return [];
      }

      return await getWalletTransactionsForWallet(
        wallet.id,
        limit: limit,
        offset: offset,
        type: type,
        throwOnError: throwOnError,
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('خطا در دریافت تاریخچه کیف پول: $e');
        debugPrint('WALLET_TX stack: $st');
      }
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// دریافت آمار کیف پول
  Future<Map<String, dynamic>> getWalletStats() async {
    try {
      final wallet = await getUserWallet();
      if (wallet == null) return {};

      final transactions = await getWalletTransactions(limit: 1000);

      final chargeTransactions = transactions.where(
        (t) => t.type == WalletTransactionType.charge,
      );
      final paymentTransactions = transactions.where(
        (t) => t.type == WalletTransactionType.payment,
      );
      final bonusTransactions = transactions.where(
        (t) => t.type == WalletTransactionType.bonus,
      );

      return {
        'current_balance':
            wallet.availableBalance, // استفاده از available_balance
        'available_balance': wallet.availableBalance,
        'blocked_balance': wallet.blockedBalance,
        'total_balance': wallet.balance, // کل موجودی (available + blocked)
        'total_charged': wallet.totalCharged,
        'total_spent': wallet.totalSpent,
        'total_transactions': transactions.length,
        'charge_count': chargeTransactions.length,
        'payment_count': paymentTransactions.length,
        'bonus_count': bonusTransactions.length,
        'last_transaction_date': wallet.lastTransactionDate?.toIso8601String(),
      };
    } catch (e) {
      if (kDebugMode) {
        debugPrint('خطا در دریافت آمار کیف پول: $e');
      }
      return {};
    }
  }

  /// متدهای کمکی خصوصی

  /// بررسی وجود کیف پول برای کاربر

  /// ایجاد کیف پول جدید برای کاربر
}
