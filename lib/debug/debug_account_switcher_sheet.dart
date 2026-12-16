import 'dart:async';

import 'package:gymaipro/core/user_facing_error.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/debug/debug_account_switch_service.dart';
import 'package:gymaipro/debug/debug_premium_service.dart';
import 'package:gymaipro/debug/debug_saved_sessions_service.dart';
import 'package:gymaipro/debug/debug_test_accounts.dart';
import 'package:gymaipro/payment/models/coach_plan_catalog.dart';
import 'package:gymaipro/payment/models/subscription.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Bottom sheet: debug account switch + grant/revoke AI premium.
Future<void> showDebugAccountSwitcherSheet(BuildContext context) async {
  assert(kDebugMode, 'showDebugAccountSwitcherSheet is debug-only');
  if (!kDebugMode) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppTheme.darkCardColor
        : AppTheme.lightCardColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
    ),
    builder: (sheetContext) => const DebugAccountSwitcherSheet(),
  );
}

class DebugAccountSwitcherSheet extends StatefulWidget {
  const DebugAccountSwitcherSheet({super.key});

  @override
  State<DebugAccountSwitcherSheet> createState() =>
      _DebugAccountSwitcherSheetState();
}

class _DebugAccountSwitcherSheetState extends State<DebugAccountSwitcherSheet> {
  final _service = DebugAccountSwitchService();
  final _savedService = DebugSavedSessionsService();
  final _premium = DebugPremiumService();

  String? _switchingPhone;
  String? _switchingSavedUserId;
  bool _premiumBusy = false;
  String? _error;
  Subscription? _activePremium;
  bool _premiumLoaded = false;
  List<DebugSavedSession> _savedSessions = const <DebugSavedSession>[];
  bool _savedLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPremium());
    unawaited(_loadSavedSessions());
  }

  Future<void> _loadSavedSessions() async {
    try {
      final list = await _savedService.listSessions();
      if (!mounted) return;
      setState(() {
        _savedSessions = list;
        _savedLoaded = true;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _savedLoaded = true;
      });
    }
  }

  Future<void> _onSwitchSaved(DebugSavedSession session) async {
    if (_switchingPhone != null ||
        _switchingSavedUserId != null ||
        _premiumBusy) {
      return;
    }
    setState(() {
      _switchingSavedUserId = session.userId;
      _error = null;
    });
    Navigator.of(context).pop();

    try {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final host = appNavigatorKey.currentContext;
      if (host != null && host.mounted) {
        ScaffoldMessenger.of(host).showSnackBar(
          SnackBar(
            content: Text(
              'سوییچ به ${session.titleFa} (${session.roleFa})...',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      await _savedService.switchToSaved(session);
    } on Object catch (e) {
      final host = appNavigatorKey.currentContext;
      if (host == null || !host.mounted) return;
      ScaffoldMessenger.of(host).showSnackBar(
        SnackBar(
          content: Text(
            UserFacingError.message(
              e,
              fallback: 'تعویض حساب انجام نشد؛ دوباره تلاش کن',
            ),
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openAddAccountDialog() async {
    final phoneCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    var otpSent = false;
    var busy = false;
    String? dialogError;

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: AlertDialog(
                title: const Text(
                  'افزودن اکانت جدید با OTP',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      otpSent
                          ? 'کد پیامکی ارسال‌شده به ${phoneCtrl.text.trim()} را وارد کن:'
                          : 'شماره موبایل اکانت دوم/سوم (ورزشکار، مربی یا ادمین) را بزن؛ یک‌بار با OTP ذخیره می‌شود و بعد با ۱ کلیک سوییچ می‌کنی.',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5.sp,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    TextField(
                      controller: phoneCtrl,
                      enabled: !busy && !otpSent,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'شماره موبایل (مثلاً 0912...)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (otpSent) ...[
                      SizedBox(height: 10.h),
                      TextField(
                        controller: codeCtrl,
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                          labelText: 'کد تایید پیامکی (۶ رقم)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                    if (dialogError != null) ...[
                      SizedBox(height: 8.h),
                      Text(
                        dialogError!,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          color: Colors.redAccent,
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: busy ? null : () => Navigator.of(ctx).pop(false),
                    child: const Text('بستن'),
                  ),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            setDialogState(() {
                              busy = true;
                              dialogError = null;
                            });
                            try {
                              if (!otpSent) {
                                await _savedService.sendOtpForAccount(
                                  phoneCtrl.text,
                                );
                                setDialogState(() {
                                  otpSent = true;
                                  busy = false;
                                });
                              } else {
                                Navigator.of(ctx).pop(true);
                              }
                            } on Object catch (e) {
                              setDialogState(() {
                                busy = false;
                                dialogError = UserFacingError.message(e);
                              });
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.goldColor,
                      foregroundColor: Colors.black,
                    ),
                    child: busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(otpSent ? 'ورود و ذخیره' : 'ارسال کد پیامکی'),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (added != true || !mounted) {
      phoneCtrl.dispose();
      codeCtrl.dispose();
      return;
    }

    final rawPhone = phoneCtrl.text;
    final rawCode = codeCtrl.text;
    phoneCtrl.dispose();
    codeCtrl.dispose();

    Navigator.of(context).pop();
    try {
      await _savedService.verifyAndSwitchNewAccount(
        rawPhone: rawPhone,
        code: rawCode,
      );
    } on Object catch (e) {
      final host = appNavigatorKey.currentContext;
      if (host == null || !host.mounted) return;
      ScaffoldMessenger.of(host).showSnackBar(
        SnackBar(
          content: Text(
            UserFacingError.message(e),
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _loadPremium() async {
    try {
      final sub = await _premium.currentPremium();
      if (!mounted) return;
      setState(() {
        _activePremium = sub;
        _premiumLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _activePremium = null;
        _premiumLoaded = true;
      });
    }
  }

  Future<void> _onSelect(DebugTestAccount account) async {
    if (_switchingPhone != null || _premiumBusy) return;
    setState(() {
      _switchingPhone = account.phone;
      _error = null;
    });

    Navigator.of(context).pop();

    try {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      final host = appNavigatorKey.currentContext;
      if (host != null && host.mounted) {
        ScaffoldMessenger.of(host).showSnackBar(
          SnackBar(
            content: Text(
              'سوییچ به ${account.labelFa}...',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
      await _service.switchTo(account);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('DEBUG switch failed: $e');
      }
      final host = appNavigatorKey.currentContext;
      if (host == null || !host.mounted) return;
      ScaffoldMessenger.of(host).showSnackBar(
        SnackBar(
          content: Text(
            UserFacingError.message(
              e,
              fallback: 'تعویض حساب آزمایشی انجام نشد؛ دوباره تلاش کن',
            ),
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'بستن',
            onPressed: () => ScaffoldMessenger.of(host).hideCurrentSnackBar(),
          ),
        ),
      );
    }
  }

  Future<void> _grantPremium({required String planId}) async {
    if (_premiumBusy || _switchingPhone != null) return;
    setState(() {
      _premiumBusy = true;
      _error = null;
    });
    try {
      final sub = await _premium.grantPremium(planId: planId);
      if (!mounted) return;
      setState(() {
        _activePremium = sub;
        _premiumBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${CoachPlanCatalog.productTitle} فعال شد '
            '(دیباگ · ${CoachPlanCatalog.defaultValidityDays} روز)',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
          backgroundColor: Colors.green.shade700,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _premiumBusy = false;
        _error = UserFacingError.message(e);
      });
    }
  }

  Future<void> _revokePremium() async {
    if (_premiumBusy || _switchingPhone != null) return;
    setState(() {
      _premiumBusy = true;
      _error = null;
    });
    try {
      await _premium.revokePremium();
      if (!mounted) return;
      setState(() {
        _activePremium = null;
        _premiumBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'پرمیوم دیباگ حذف شد',
            style: TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _premiumBusy = false;
        _error = UserFacingError.message(e);
      });
    }
  }

  IconData _iconForRole(String role) {
    switch (role) {
      case 'admin':
        return LucideIcons.shield;
      case 'trainer':
        return LucideIcons.dumbbell;
      default:
        return LucideIcons.user;
    }
  }

  List<Widget> _accountGroup({
    required String title,
    required List<DebugTestAccount> accounts,
    required Color textColor,
    required Color secondary,
    required bool locked,
  }) {
    return [
      SizedBox(height: 12.h),
      Text(
        title,
        style: TextStyle(
          color: secondary,
          fontSize: 11.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
      SizedBox(height: 8.h),
      ...accounts.map((account) {
        final busy = _switchingPhone == account.phone;
        return Padding(
          padding: EdgeInsets.only(bottom: 8.h),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
              side: BorderSide(
                color: AppTheme.goldColor.withValues(alpha: 0.35),
              ),
            ),
            leading: busy
                ? SizedBox(
                    width: 24.w,
                    height: 24.w,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_iconForRole(account.role), color: AppTheme.goldColor),
            title: Text(
              account.labelFa,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w600,
                fontSize: 14.sp,
              ),
            ),
            subtitle: Text(
              '${account.username} · ${account.phone}',
              style: TextStyle(color: secondary, fontSize: 11.sp),
            ),
            trailing: Text(
              account.role,
              style: TextStyle(
                color: AppTheme.goldColor.withValues(alpha: 0.9),
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: locked ? null : () => _onSelect(account),
          ),
        );
      }),
    ];
  }

  String _planLabel(Subscription sub) {
    final plan = CoachPlanCatalog.planFromSubscriptionType(sub.type);
    return CoachPlanCatalog.persianTitle(plan);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppTheme.darkTextColor : AppTheme.lightTextColor;
    final secondary = textColor.withValues(alpha: 0.65);
    final locked =
        _switchingPhone != null ||
        _switchingSavedUserId != null ||
        _premiumBusy;
    final isLocalServer = _savedService.isLocalServer;
    final currentUserId = GymBackend.instance.client.auth.currentUser?.id;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 24.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: secondary,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              'ابزارهای دیباگ و سوییچ اکانت',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.goldColor,
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              isLocalServer
                  ? 'متصل به سرور محلی — سوییچ ۹ اکانت آماده + نشست‌های ذخیره‌شده فعال است'
                  : 'متصل به سرور زنده — اکانت‌هایت را یک‌بار با OTP اضافه کن و با ۱ کلیک بینشان سوییچ کن',
              textAlign: TextAlign.center,
              style: TextStyle(color: secondary, fontSize: 12.sp),
            ),
            SizedBox(height: 18.h),
            Text(
              'اکانت‌های ذخیره‌شده روی گوشی (بدون کابل)',
              style: TextStyle(
                color: textColor,
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 8.h),
            if (!_savedLoaded)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (_savedSessions.isEmpty)
              Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: Text(
                  'هنوز اکانتی ذخیره نشده؛ با دکمه زیر اکانتت را اضافه کن.',
                  style: TextStyle(color: secondary, fontSize: 12.sp),
                ),
              )
            else
              ..._savedSessions.map((session) {
                final isCurrent = session.userId == currentUserId;
                final busy = _switchingSavedUserId == session.userId;
                return Padding(
                  padding: EdgeInsets.only(bottom: 8.h),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      side: BorderSide(
                        color: isCurrent
                            ? Colors.green.withValues(alpha: 0.7)
                            : AppTheme.goldColor.withValues(alpha: 0.4),
                        width: isCurrent ? 1.5 : 1,
                      ),
                    ),
                    leading: busy
                        ? SizedBox(
                            width: 24.w,
                            height: 24.w,
                            child: const CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            _iconForRole(session.role),
                            color: isCurrent
                                ? Colors.green
                                : AppTheme.goldColor,
                          ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(
                            session.titleFa,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.sp,
                            ),
                          ),
                        ),
                        if (isCurrent)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 2.h,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'فعال',
                              style: TextStyle(
                                color: Colors.green,
                                fontSize: 10.5.sp,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    subtitle: Text(
                      '${session.roleFa} · ${session.phone}',
                      style: TextStyle(color: secondary, fontSize: 11.5.sp),
                    ),
                    trailing: isCurrent
                        ? null
                        : IconButton(
                            icon: Icon(
                              LucideIcons.trash2,
                              size: 18.sp,
                              color: secondary,
                            ),
                            onPressed: locked
                                ? null
                                : () async {
                                    await _savedService.removeSession(
                                      session.userId,
                                    );
                                    await _loadSavedSessions();
                                  },
                          ),
                    onTap: locked ? null : () => _onSwitchSaved(session),
                  ),
                );
              }),
            FilledButton.icon(
              onPressed: locked ? null : _openAddAccountDialog,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.goldColor,
                foregroundColor: Colors.black,
                padding: EdgeInsets.symmetric(vertical: 12.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
              ),
              icon: const Icon(LucideIcons.userPlus, size: 18),
              label: Text(
                'افزودن اکانت جدید با کد پیامکی (OTP)',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                  fontSize: 13.sp,
                ),
              ),
            ),
            SizedBox(height: 20.h),
            Text(
              'پرمیوم هوش مصنوعی',
              style: TextStyle(
                color: textColor,
                fontSize: 13.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              _premiumLoaded
                  ? (_activePremium == null
                        ? 'وضعیت فعلی: رایگان'
                        : 'وضعیت فعلی: ${_planLabel(_activePremium!)} · تا ${_activePremium!.expiryDate.toLocal().toString().split(' ').first}')
                  : 'در حال خواندن وضعیت…',
              style: TextStyle(color: secondary, fontSize: 11.5.sp),
            ),
            SizedBox(height: 10.h),
            _DebugActionTile(
              icon: LucideIcons.clipboardList,
              title: 'خرید برنامه مربی هوشمند با کیف پول',
              subtitle:
                  'مبلغ و مدت از سرور خوانده می‌شود؛ موجودی کیف پول کسر می‌شود',
              busy: _premiumBusy,
              enabled: !locked,
              onTap: () => _grantPremium(planId: CoachPlanCatalog.coachProId),
            ),
            SizedBox(height: 8.h),
            _DebugActionTile(
              icon: LucideIcons.circleMinus,
              title: 'حذف دسترسی برنامه',
              subtitle: 'لغو پاس فعال',
              busy: _premiumBusy,
              enabled: !locked && _activePremium != null,
              destructive: true,
              onTap: _revokePremium,
            ),
            if (isLocalServer) ...[
              SizedBox(height: 20.h),
              Text(
                '۹ اکانت آزمایشی سرور محلی',
                style: TextStyle(
                  color: textColor,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              ..._accountGroup(
                title: 'ورزشکاران',
                accounts: DebugTestAccounts.athletes,
                textColor: textColor,
                secondary: secondary,
                locked: locked,
              ),
              ..._accountGroup(
                title: 'مربیان',
                accounts: DebugTestAccounts.trainers,
                textColor: textColor,
                secondary: secondary,
                locked: locked,
              ),
              ..._accountGroup(
                title: 'ادمین',
                accounts: const [DebugTestAccounts.admin],
                textColor: textColor,
                secondary: secondary,
                locked: locked,
              ),
            ],
            if (_error != null) ...[
              SizedBox(height: 8.h),
              Text(
                _error!,
                style: TextStyle(color: Colors.redAccent, fontSize: 12.sp),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DebugActionTile extends StatelessWidget {
  const _DebugActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.enabled,
    this.busy = false,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;
  final bool busy;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppTheme.darkTextColor : AppTheme.lightTextColor;
    final accent = destructive ? Colors.redAccent : AppTheme.goldColor;

    return ListTile(
      enabled: enabled,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
        side: BorderSide(color: accent.withValues(alpha: 0.35)),
      ),
      leading: busy
          ? SizedBox(
              width: 24.w,
              height: 24.w,
              child: CircularProgressIndicator(strokeWidth: 2, color: accent),
            )
          : Icon(icon, color: accent),
      title: Text(
        title,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 14.sp,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: textColor.withValues(alpha: 0.65),
          fontSize: 11.sp,
        ),
      ),
      onTap: enabled && !busy ? onTap : null,
    );
  }
}
