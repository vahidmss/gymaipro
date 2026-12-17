import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/ai/entitlement/coach_subscription_plan.dart';
import 'package:gymaipro/design_system/theme/gym_theme_context.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:gymaipro/payment/models/ai_coach_plan_price.dart';
import 'package:gymaipro/payment/models/coach_plan_catalog.dart';
import 'package:gymaipro/payment/services/ai_coach_plan_price_service.dart';
import 'package:gymaipro/payment/services/coach_plan_payment_service.dart';
import 'package:gymaipro/payment/services/pending_direct_payment_tracker.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';
import 'package:gymaipro/payment/widgets/purchase_success_dialog.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/external_url_launcher.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/core/user_facing_error.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/utils/support_launcher.dart';

/// شیت خرید «برنامه مربی هوشمند» (تک‌محصول)
Future<bool?> showCoachPlanPurchaseSheet(
  BuildContext context, {
  required CoachSubscriptionPlan currentPlan,
  bool openProgramBuilderOnSuccess = true,
  String? returnTarget,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => CoachPlanPurchaseSheet(
      currentPlan: currentPlan,
      openProgramBuilderOnSuccess: openProgramBuilderOnSuccess,
      returnTarget: returnTarget,
    ),
  );
}

class CoachPlanPurchaseSheet extends StatefulWidget {
  const CoachPlanPurchaseSheet({
    required this.currentPlan,
    this.openProgramBuilderOnSuccess = true,
    this.returnTarget,
    super.key,
  });

  final CoachSubscriptionPlan currentPlan;
  final bool openProgramBuilderOnSuccess;

  /// Persisted for Zibal/PWA return so deeplink can reopen the right screen.
  final String? returnTarget;

  @override
  State<CoachPlanPurchaseSheet> createState() => _CoachPlanPurchaseSheetState();
}

enum _PayPhase { idle, processing, success }

class _CoachPlanPurchaseSheetState extends State<CoachPlanPurchaseSheet> {
  final AiCoachPlanPriceService _priceService = AiCoachPlanPriceService();
  final CoachPlanPaymentService _paymentService = CoachPlanPaymentService();
  final WalletService _walletService = WalletService();
  final TextEditingController _discountController = TextEditingController();

  List<AiCoachPlanPrice> _prices = const [];
  String? _selectedPlanId;
  int? _walletBalance;
  Map<String, dynamic>? _quote;
  String? _quotedCode;
  String _inputCode = '';
  bool _isQuoting = false;
  int _quoteVersion = 0;
  bool _loading = true;
  _PayPhase _phase = _PayPhase.idle;
  String? _errorMessage;
  String? _tappedMethod;
  bool _showDiscountField = false;

  @override
  void initState() {
    super.initState();
    _discountController.addListener(_onCodeChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _quoteVersion++;
    _discountController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _quoteVersion++;
    setState(() {
      _loading = true;
      _quote = null;
      _errorMessage = null;
      _phase = _PayPhase.idle;
    });
    try {
      final prices = await _priceService.getActiveSellablePrices();
      final wallet = await _walletService.getUserWallet();
      if (!mounted) return;
      final active = prices.where((p) => p.isActive).toList();
      setState(() {
        _prices = active;
        _selectedPlanId = active.isEmpty ? null : active.first.planId;
        _walletBalance = wallet?.availableBalance;
        _loading = false;
      });
      await _refreshQuote();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _prices = [];
        _selectedPlanId = null;
        _errorMessage = UserFacingError.message(error);
      });
    }
  }

  AiCoachPlanPrice? get _selectedPrice {
    final id = _selectedPlanId;
    if (id == null) return null;
    for (final p in _prices) {
      if (p.planId == id) return p;
    }
    return null;
  }

  int? get _finalAmount => (_quote?['final_amount'] as num?)?.toInt();
  bool get _busy =>
      _phase == _PayPhase.processing || _phase == _PayPhase.success;
  bool get _canPay =>
      !_busy &&
      !_isQuoting &&
      _selectedPrice?.isActive == true &&
      _finalAmount != null;
  bool get _hasSupport => [
    AppConfig.supportPhone,
    AppConfig.supportWhatsApp,
    AppConfig.supportTelegram,
  ].any((v) => v.trim().isNotEmpty);

  void _onCodeChanged() {
    final code = _discountController.text.trim().toUpperCase();
    if (code == _inputCode) return;
    _inputCode = code;
    if (_quote != null && code == (_quotedCode ?? '')) return;
    _quoteVersion++;
    setState(() {
      _quote = null;
      _isQuoting = false;
      _errorMessage = null;
    });
    if (code.isEmpty) unawaited(_refreshQuote());
  }

  Future<void> _refreshQuote() async {
    final price = _selectedPrice;
    if (price == null || !price.isActive || _busy) return;
    final version = ++_quoteVersion;
    final code = _discountController.text.trim().toUpperCase();
    setState(() {
      _isQuoting = true;
      _quote = null;
      _errorMessage = null;
    });
    try {
      final result = await FinanceApi.post('quote', {
        'kind': 'COACH_PLAN',
        'sku': price.planId,
        'paymentMethod': 'wallet',
        if (code.isNotEmpty) 'discountCode': code,
      });
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _quote = result;
        _quotedCode = code;
        _isQuoting = false;
      });
    } catch (error) {
      if (!mounted || version != _quoteVersion) return;
      setState(() {
        _isQuoting = false;
        _errorMessage = FinanceApi.message(error);
      });
    }
  }

  void _openFreeWorkout() {
    final navigator = Navigator.of(context);
    navigator.pop(false);
    navigator.pushNamed('/workout-log');
  }

  Future<void> _pay(String method) async {
    final price = _selectedPrice;
    final amount = _finalAmount;
    if (!_canPay || price == null || amount == null) return;
    if (method == 'direct' && !AppConfig.onlinePaymentEnabled) return;
    if (method == 'wallet' &&
        amount > 0 &&
        (_walletBalance == null || _walletBalance! < amount))
      return;
    setState(() {
      _phase = _PayPhase.processing;
      _tappedMethod = method;
      _errorMessage = null;
    });
    try {
      final result = await _paymentService.purchasePlan(
        planId: price.planId,
        paymentMethod: method,
        discountCode: _quotedCode?.isNotEmpty == true ? _quotedCode : null,
        expectedOriginalAmountRial: (_quote!['original_amount'] as num).toInt(),
        expectedAmountRial: amount,
      );
      if (!mounted) return;
      if (result['status'] == 'completed') {
        await HapticFeedback.heavyImpact();
        if (!mounted) return;
        setState(() => _phase = _PayPhase.success);
        final navigator = Navigator.of(context);
        final parentContext = navigator.context;
        final openBuilder = widget.openProgramBuilderOnSuccess;
        navigator.pop(true);
        if (!openBuilder || !parentContext.mounted) return;
        await PurchaseSuccessDialog.show(
          parentContext,
          serviceName: price.title,
          trainerName: 'مربی هوشمند جیم‌آی',
          onViewPrograms: () {},
        );
        if (parentContext.mounted) {
          await WorkoutProgramRequestNavigation.open(parentContext);
        }
        return;
      }
      final url = result['payment_url']?.toString();
      final id = result['transaction_id']?.toString();
      final track = result['trackId']?.toString();
      if (result['success'] == true &&
          url != null &&
          id != null &&
          track != null) {
        await PendingDirectPaymentTracker.instance.track(
          type: 'coach_plan',
          transactionId: id,
          trackId: track,
          returnTarget: widget.returnTarget,
        );
        final launched = await ExternalUrlLauncher.openPaymentUrl(url);
        if (launched) {
          if (mounted) Navigator.of(context).pop(false);
          return;
        }
        if (!mounted) return;
        setState(() {
          _phase = _PayPhase.idle;
          _errorMessage = 'مرورگر باز نشد؛ دوباره پرداخت آنلاین را بزن. درخواست قبلی برای پیگیری حفظ شده است.';
        });
        return;
      }
      if (mounted)
        setState(() {
          _phase = _PayPhase.idle;
          _errorMessage = UserFacingError.message(
            BackendException(result['error']?.toString() ?? ''),
          );
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _phase = _PayPhase.idle;
          _errorMessage = FinanceApi.message(error);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.gymCard,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        child: SafeArea(
          top: false,
          child: _loading
              ? Padding(
                  padding: EdgeInsets.all(32.w),
                  child: const Center(child: CircularProgressIndicator()),
                )
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 20.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40.w,
                          height: 4.h,
                          decoration: BoxDecoration(
                            color: context.gymTextSecondary.withValues(
                              alpha: 0.35,
                            ),
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        CoachPlanCatalog.productTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                          color: context.gymTextPrimary,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        CoachPlanCatalog.isPaidAiProgramPlan(widget.currentPlan)
                            ? 'خرید دوباره دوره برنامه‌ات را تمدید می‌کند'
                            : 'برنامه اختصاصی، تایمر استراحت، تحلیل و مشاوره نامحدود مربی هوشمند',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: context.gymTextSecondary,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      if (_prices.isEmpty) ...[
                        const Text(
                          'خرید این برنامه فعلاً در دسترس نیست. می‌توانی دوباره بررسی کنی یا با برنامهٔ رایگان شروع کنی.',
                          textAlign: TextAlign.center,
                        ),
                        TextButton.icon(
                          onPressed: _load,
                          icon: const Icon(LucideIcons.refreshCw),
                          label: const Text('بررسی دوباره'),
                        ),
                        TextButton(
                          onPressed: _openFreeWorkout,
                          child: const Text('شروع تمرین رایگان'),
                        ),
                      ] else ...[
                        _buildPlanCard(_prices.first),
                        SizedBox(height: 10.h),
                        if (!_showDiscountField &&
                            _discountController.text.trim().isEmpty)
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: TextButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => setState(
                                        () => _showDiscountField = true,
                                      ),
                              icon: const Icon(LucideIcons.ticket, size: 16),
                              label: const Text('کد تخفیف داری؟'),
                            ),
                          )
                        else ...[
                          TextField(
                            controller: _discountController,
                            enabled: !_busy,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) {
                              FocusScope.of(context).unfocus();
                              _refreshQuote();
                            },
                            decoration: InputDecoration(
                              labelText: 'کد تخفیف (اختیاری)',
                              border: const OutlineInputBorder(),
                              prefixIcon: Icon(
                                LucideIcons.ticket,
                                color: context.gymTextSecondary,
                              ),
                            ),
                          ),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton.icon(
                              onPressed: _busy || _isQuoting
                                  ? null
                                  : _refreshQuote,
                              icon: _isQuoting
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(LucideIcons.ticketCheck),
                              label: Text(
                                _discountController.text.trim().isEmpty
                                    ? 'به‌روزرسانی مبلغ'
                                    : 'اعمال کد تخفیف',
                              ),
                            ),
                          ),
                        ],
                        if (_finalAmount != null) ...[
                          if (((_quote?['discount_amount'] as num?)?.toInt() ??
                                  0) >
                              0)
                            Text(
                              'تخفیف اعمال‌شده: ${PaymentConstants.formatAmount((_quote!['discount_amount'] as num).toInt())}',
                              style: TextStyle(color: context.gymPrimary),
                            ),
                          Text(
                            'مبلغ قابل پرداخت: ${PaymentConstants.formatAmount(_finalAmount!)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: context.gymTextPrimary,
                              fontSize: 15.sp,
                            ),
                          ),
                        ] else if (!_isQuoting)
                          const Text(
                            'برای دیدن مبلغ نهایی، کد تخفیف را بررسی کن یا آن را پاک کن.',
                          ),
                        SizedBox(height: 8.h),
                        Text(
                          _walletBalance == null
                              ? 'موجودی کیف پول دریافت نشد'
                              : 'موجودی کیف پول: ${PaymentConstants.formatAmount(_walletBalance!)}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: context.gymTextSecondary,
                          ),
                        ),
                        if (_walletBalance == null)
                          TextButton(
                            onPressed: _busy ? null : _load,
                            child: const Text('دریافت دوبارهٔ موجودی'),
                          ),
                        if (_finalAmount != null &&
                            _walletBalance != null &&
                            _walletBalance! < _finalAmount!)
                          Text(
                            '${PaymentConstants.formatAmount(_finalAmount! - _walletBalance!)} تا پرداخت با کیف پول کم داری',
                            style: TextStyle(color: context.gymTextSecondary),
                          ),
                        if (_errorMessage != null) ...[
                          SizedBox(height: 12.h),
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(
                                color: Colors.red.shade700,
                                fontSize: 13.sp,
                              ),
                            ),
                          ),
                        ],
                        SizedBox(height: 16.h),
                        if (_phase == _PayPhase.success)
                          Center(
                            child: Icon(
                              LucideIcons.circleCheck,
                              color: Colors.green,
                              size: 48.sp,
                            ),
                          )
                        else ...[
                          Builder(
                            builder: (_) {
                              final walletEnough =
                                  _finalAmount == 0 ||
                                  (_walletBalance != null &&
                                      _finalAmount != null &&
                                      _walletBalance! >= _finalAmount!);
                              final preferOnline =
                                  AppConfig.onlinePaymentEnabled &&
                                  !walletEnough;
                              final onlineButton = _PayButton(
                                label: AppConfig.onlinePaymentEnabled
                                    ? (_finalAmount == null
                                          ? 'پرداخت آنلاین با کارت بانکی'
                                          : 'پرداخت آنلاین ${PaymentConstants.formatAmount(_finalAmount!)} با کارت بانکی')
                                    : 'پرداخت آنلاین فعلاً غیرفعال است',
                                icon: LucideIcons.creditCard,
                                loading:
                                    _phase == _PayPhase.processing &&
                                    _tappedMethod == 'direct',
                                enabled:
                                    _canPay && AppConfig.onlinePaymentEnabled,
                                outlined: !preferOnline,
                                onTap: () => _pay('direct'),
                              );
                              final walletButton = _PayButton(
                                label: _finalAmount == null
                                    ? 'پرداخت از کیف پول'
                                    : 'پرداخت ${PaymentConstants.formatAmount(_finalAmount!)} از کیف پول',
                                icon: LucideIcons.wallet,
                                loading:
                                    _phase == _PayPhase.processing &&
                                    _tappedMethod == 'wallet',
                                enabled: _canPay && walletEnough,
                                outlined: preferOnline,
                                onTap: () => _pay('wallet'),
                              );
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: preferOnline
                                    ? <Widget>[
                                        onlineButton,
                                        SizedBox(height: 10.h),
                                        walletButton,
                                      ]
                                    : <Widget>[
                                        walletButton,
                                        SizedBox(height: 10.h),
                                        onlineButton,
                                      ],
                              );
                            },
                          ),
                          if (!AppConfig.onlinePaymentEnabled &&
                              _walletBalance != null &&
                              _finalAmount != null &&
                              _walletBalance! < _finalAmount!) ...[
                            SizedBox(height: 8.h),
                            if (_hasSupport)
                              TextButton(
                                onPressed: () =>
                                    SupportLauncher.openBestContact(context),
                                child: const Text('راهنمایی برای شارژ کیف پول'),
                              ),
                            if (!CoachPlanCatalog.isPaidAiProgramPlan(
                              widget.currentPlan,
                            ))
                              TextButton(
                                onPressed: _openFreeWorkout,
                                child: const Text(
                                  'فعلاً تمرین رایگان را امتحان کن',
                                ),
                              ),
                          ],
                        ],
                      ],
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildPlanCard(AiCoachPlanPrice price) {
    final hasPass = CoachPlanCatalog.isPaidAiProgramPlan(widget.currentPlan);
    final features = price.features.isNotEmpty
        ? price.features
        : CoachPlanCatalog.productFeatures;
    final title = price.title.isNotEmpty
        ? price.title
        : CoachPlanCatalog.productTitle;
    final description = price.description.isNotEmpty
        ? price.description
        : CoachPlanCatalog.productDescription;
    final days = price.validityDays > 0
        ? price.validityDays
        : CoachPlanCatalog.defaultValidityDays;

    return Material(
      color: context.gymPrimary.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(14.r),
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: context.gymPrimary, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15.sp,
                      color: context.gymTextPrimary,
                    ),
                  ),
                ),
                if (hasPass)
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8.w,
                      vertical: 2.h,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.goldColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      'قابل تمدید',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppTheme.goldColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              hasPass
                  ? 'خرید مجدد دوره را تمدید می‌کند و دسترسی ابزارها را ادامه می‌دهد.'
                  : description,
              style: TextStyle(
                fontSize: 12.sp,
                color: context.gymTextSecondary,
              ),
            ),
            SizedBox(height: 8.h),
            Builder(
              builder: (_) {
                final displayAmount =
                    (_quote?['original_amount'] as num?)?.toInt() ??
                    price.priceRial;
                final perDay = days > 0 ? (displayAmount / days).round() : 0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${PaymentConstants.formatAmount(displayAmount)} · ${days} روز',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: context.gymTextPrimary,
                      ),
                    ),
                    if (perDay > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        'حدود ${PaymentConstants.formatAmount(perDay)} در روز، کمتر از یک‌دهم هزینه مربی خصوصی',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: context.gymPrimary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'بدون تمدید خودکار · شروع دوره $days روزه از لحظه تحویل برنامه',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 13,
                        color: context.gymTextSecondary,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            ...features
                .take(6)
                .map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.check,
                          size: 16,
                          color: context.gymPrimary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 14,
                              color: context.gymTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _PayButton extends StatelessWidget {
  const _PayButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.enabled,
    required this.loading,
    this.outlined = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;
  final bool loading;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final child = loading
        ? SizedBox(
            width: 20.w,
            height: 20.w,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: outlined ? context.gymPrimary : Colors.black,
            ),
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18.sp),
              SizedBox(width: 8.w),
              Flexible(child: Text(label, textAlign: TextAlign.center)),
            ],
          );

    if (outlined) {
      return OutlinedButton(
        onPressed: enabled ? onTap : null,
        style: OutlinedButton.styleFrom(
          foregroundColor: context.gymPrimary,
          side: BorderSide(color: context.gymPrimary),
          padding: EdgeInsets.symmetric(vertical: 14.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
        child: child,
      );
    }

    return ElevatedButton(
      onPressed: enabled ? onTap : null,
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.goldColor,
        foregroundColor: Colors.black,
        padding: EdgeInsets.symmetric(vertical: 14.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      child: child,
    );
  }
}
