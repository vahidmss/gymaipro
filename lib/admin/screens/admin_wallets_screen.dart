import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/admin/console/admin_safety_dialogs.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/admin/services/admin_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/version_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه مدیریت کیف پول‌ها
class AdminWalletsScreen extends StatefulWidget {
  const AdminWalletsScreen({super.key});

  @override
  State<AdminWalletsScreen> createState() => _AdminWalletsScreenState();
}

class _AdminWalletsScreenState extends State<AdminWalletsScreen> {
  final AdminService _adminService = AdminService();
  final Set<String> _processingIds = <String>{};
  List<Map<String, dynamic>> _wallets = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    setState(() => _isLoading = true);
    try {
      final wallets = await _adminService.getAllWallets();
      if (mounted) {
        setState(() {
          _wallets = wallets;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  int? _parseTomanInput(String raw) {
    final normalized = VersionUtils.normalizeDigits(raw)
        .replaceAll(',', '')
        .replaceAll('٬', '')
        .trim();
    return int.tryParse(normalized);
  }

  Future<void> _chargeWallet(String userId) async {
    if (userId.isEmpty || _processingIds.contains(userId)) return;
    final amountController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('شارژ دستی کیف پول'),
        content: TextField(
          controller: amountController,
          decoration: const InputDecoration(
            labelText: 'مبلغ (تومان)',
            border: OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لغو'),
          ),
          TextButton(
            onPressed: () {
              if (amountController.text.trim().isNotEmpty) {
                Navigator.pop(context, true);
              }
            },
            child: const Text('ادامه'),
          ),
        ],
      ),
    );

    final amountToman = _parseTomanInput(amountController.text) ?? 0;
    amountController.dispose();

    if (confirmed != true || !mounted) return;

    if (amountToman <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('مبلغ باید بیشتر از صفر باشد'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final amountRial = amountToman * 10;
    final reason = await showAdminReasonDialog(
      context,
      title: 'تأیید شارژ دستی کیف پول',
      description:
          'مبلغ ${PaymentConstants.formatAmount(amountRial)} به کیف پول این کاربر اضافه می‌شود. دلیل را ثبت کنید.',
      confirmLabel: 'ثبت شارژ',
    );
    if (reason == null || !mounted) return;

    setState(() => _processingIds.add(userId));
    try {
      final success = await _adminService.chargeWalletManually(
        userId,
        amountRial,
        reason,
      );
      if (!mounted) return;
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'finance',
          action: 'WALLET_MANUAL_CHARGE',
          severity: 'warning',
          targetType: 'wallet',
          targetId: userId,
          summary: 'شارژ دستی کیف پول به مبلغ ${PaymentConstants.formatAmount(amountRial)}',
          reason: reason,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('کیف پول با موفقیت شارژ شد'),
            backgroundColor: Colors.green,
          ),
        );
        await _loadWallets();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در شارژ کیف پول'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(userId));
    }
  }

  Future<void> _adjustWalletBalance(String userId, int currentTotalBalance) async {
    if (userId.isEmpty || _processingIds.contains(userId)) return;
    final currentToman = currentTotalBalance ~/ 10;
    final balanceController = TextEditingController(text: currentToman.toString());

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('اصلاح موجودی کل کیف پول'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'موجودی کل فعلی: ${PaymentConstants.formatAmount(currentTotalBalance)}',
              style: TextStyle(
                color: AppTheme.goldColor,
                fontWeight: FontWeight.bold,
                fontSize: 14.sp,
              ),
            ),
            SizedBox(height: 16.h),
            TextField(
              controller: balanceController,
              decoration: const InputDecoration(
                labelText: 'موجودی کل جدید (تومان)',
                border: OutlineInputBorder(),
                helperText: 'مثلاً برای تغییر از ۵۰۰ به ۳۰۰، عدد ۳۰۰ را وارد کنید',
              ),
              keyboardType: TextInputType.number,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('لغو'),
          ),
          TextButton(
            onPressed: () {
              if (balanceController.text.trim().isNotEmpty) {
                Navigator.pop(context, true);
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppTheme.goldColor),
            child: const Text('ادامه'),
          ),
        ],
      ),
    );

    final newBalanceToman = _parseTomanInput(balanceController.text) ?? -1;
    balanceController.dispose();

    if (confirmed != true || !mounted) return;

    if (newBalanceToman < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('موجودی نمی‌تواند منفی باشد'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final newBalanceRial = newBalanceToman * 10;
    final reason = await showAdminReasonDialog(
      context,
      title: 'تأیید اصلاح موجودی کیف پول',
      description:
          'موجودی کل از ${PaymentConstants.formatAmount(currentTotalBalance)} به ${PaymentConstants.formatAmount(newBalanceRial)} تغییر می‌کند. دلیل را ثبت کنید.',
      confirmLabel: 'ثبت اصلاح',
      destructive: newBalanceRial < currentTotalBalance,
    );
    if (reason == null || !mounted) return;

    setState(() => _processingIds.add(userId));
    try {
      final success = await _adminService.updateWalletBalanceDirectly(
        userId,
        newBalanceRial,
        reason,
      );
      if (!mounted) return;
      if (success) {
        await AdminConsoleService.instance.recordAudit(
          module: 'finance',
          action: 'WALLET_BALANCE_ADJUSTED',
          severity: 'critical',
          targetType: 'wallet',
          targetId: userId,
          summary:
              'اصلاح موجودی کیف پول از ${PaymentConstants.formatAmount(currentTotalBalance)} به ${PaymentConstants.formatAmount(newBalanceRial)}',
          reason: reason,
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'موجودی با موفقیت به ${PaymentConstants.formatAmount(newBalanceRial)} تغییر یافت',
            ),
            backgroundColor: Colors.green,
          ),
        );
        await _loadWallets();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('خطا در اصلاح موجودی'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(GymErrorCopy.from(e)),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _processingIds.remove(userId));
    }
  }

  String _getUserName(Map<String, dynamic>? user) {
    if (user == null) return 'کاربر ناشناس';
    final firstName = user['first_name'] as String?;
    final lastName = user['last_name'] as String?;
    final username = user['username'] as String?;

    if (firstName != null && lastName != null) {
      return '$firstName $lastName';
    } else if (firstName != null) {
      return firstName;
    } else if (username != null) {
      return username;
    }
    return 'کاربر ناشناس';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return _isLoading
        ? const Center(
            child: CircularProgressIndicator(
              color: AppTheme.goldColor,
            ),
          )
        : _wallets.isEmpty
            ? Center(
                child: Text(
                  'کیف پولی یافت نشد',
                  style: TextStyle(
                    color: isDark
                        ? AppTheme.darkTextColor.withValues(alpha: 0.7)
                        : AppTheme.lightTextSecondary,
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: _loadWallets,
                color: AppTheme.goldColor,
                child: ListView.builder(
                  itemCount: _wallets.length,
                  itemBuilder: (context, index) {
                    final wallet = _wallets[index];
                    final user = wallet['user'] as Map<String, dynamic>?;
                    final totalBalance =
                        (wallet['balance'] as num?)?.toInt() ?? 0;
                    final availableBalance =
                        (wallet['available_balance'] as num?)?.toInt() ??
                            totalBalance;
                    final isFrozen = wallet['is_frozen'] == true;
                    final totalCharged =
                        (wallet['total_charged'] as num?)?.toInt() ?? 0;
                    final totalSpent =
                        (wallet['total_spent'] as num?)?.toInt() ?? 0;
                    final userId = wallet['user_id'] as String? ?? '';
                    final isBusy = _processingIds.contains(userId);

                    return Card(
                      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      color: isDark ? AppTheme.darkCardColor : AppTheme.lightCardColor,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isFrozen
                              ? Colors.red.withValues(alpha: 0.2)
                              : AppTheme.goldColor.withValues(alpha: 0.2),
                          child: Icon(
                            isFrozen ? LucideIcons.lock : LucideIcons.wallet,
                            color: isFrozen ? Colors.red : null,
                          ),
                        ),
                        title: Text(
                          _getUserName(user),
                          style: TextStyle(
                            color: isDark ? AppTheme.darkTextColor : AppTheme.lightTextColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'موجودی کل: ${PaymentConstants.formatAmount(totalBalance)}',
                              style: TextStyle(
                                color: isDark
                                    ? AppTheme.darkTextColor.withValues(alpha: 0.85)
                                    : AppTheme.lightTextColor,
                                fontSize: 15.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (isFrozen || availableBalance != totalBalance)
                              Text(
                                'قابل استفاده: ${PaymentConstants.formatAmount(availableBalance)}${isFrozen ? ' (مسدود)' : ''}',
                                style: TextStyle(
                                  color: isFrozen ? Colors.red : Colors.orange,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            SizedBox(height: 4.h),
                            Text(
                              'کل شارژ: ${PaymentConstants.formatAmount(totalCharged)}',
                              style: TextStyle(
                                color: isDark
                                    ? AppTheme.darkTextColor.withValues(alpha: 0.5)
                                    : AppTheme.lightTextSecondary,
                                fontSize: 12.sp,
                              ),
                            ),
                            Text(
                              'کل خرج: ${PaymentConstants.formatAmount(totalSpent)}',
                              style: TextStyle(
                                color: isDark
                                    ? AppTheme.darkTextColor.withValues(alpha: 0.5)
                                    : AppTheme.lightTextSecondary,
                                fontSize: 12.sp,
                              ),
                            ),
                          ],
                        ),
                        trailing: PopupMenuButton<void>(
                          enabled: !isBusy,
                          icon: isBusy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(LucideIcons.moreVertical),
                          itemBuilder: (context) => [
                            PopupMenuItem<void>(
                              child: const Row(
                                children: [
                                  Icon(LucideIcons.plus, size: 18, color: Colors.green),
                                  SizedBox(width: 8),
                                  Text('شارژ دستی'),
                                ],
                              ),
                              onTap: () => _chargeWallet(userId),
                            ),
                            PopupMenuItem<void>(
                              child: Row(
                                children: [
                                  const Icon(LucideIcons.edit, size: 18, color: AppTheme.goldColor),
                                  SizedBox(width: 8.w),
                                  const Text('اصلاح موجودی کل'),
                                ],
                              ),
                              onTap: () => _adjustWalletBalance(userId, totalBalance),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
  }
}

