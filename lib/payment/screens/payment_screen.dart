import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/payment/models/discount_code.dart';
import 'package:gymaipro/payment/models/payment_plan.dart';
import 'package:gymaipro/payment/models/payment_transaction.dart';
import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/payment/services/payment_resume_tracker.dart';
import 'package:gymaipro/payment/services/pending_direct_payment_tracker.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';
import 'package:gymaipro/payment/widgets/discount_input.dart';
import 'package:gymaipro/payment/widgets/payment_method_card.dart';
import 'package:gymaipro/payment/widgets/payment_summary.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/external_url_launcher.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({required this.plan, super.key, this.metadata});
  final PaymentPlan plan;
  final Map<String, dynamic>? metadata;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final WalletService _walletService = WalletService();

  PaymentMethod _selectedPaymentMethod = PaymentMethod.direct;

  int _originalAmount = 0;
  int _discountAmount = 0;
  int _finalAmount = 0;

  DiscountCode? _appliedDiscount;
  bool _isProcessing = false;
  bool _quoteReady = false;
  bool _paymentSuccess = false;
  bool _hasWalletBalance = false;
  int _walletBalance = 0;

  @override
  void initState() {
    super.initState();
    _originalAmount = widget.plan.price;
    _finalAmount = _originalAmount;
    _loadWalletInfo();
    _loadQuote();
  }

  Map<String, dynamic> _cart() => {
    'kind': widget.plan.type == PaymentPlanType.walletCharge
        ? 'WALLET_TOPUP'
        : widget.plan.type == PaymentPlanType.trainerService
        ? 'TRAINER_SERVICE'
        : 'COACH_PLAN',
    'paymentMethod': _selectedPaymentMethod == PaymentMethod.wallet
        ? 'wallet'
        : 'direct',
    if (widget.plan.type == PaymentPlanType.walletCharge)
      'amountRial': widget.plan.price,
    if (widget.plan.type != PaymentPlanType.walletCharge &&
        widget.plan.type != PaymentPlanType.trainerService)
      'sku': widget.plan.id,
    if (widget.plan.type == PaymentPlanType.trainerService) ...{
      'trainerId': widget.metadata?['trainer_id'],
      'serviceType': widget.metadata?['service_type'],
    },
    if (_appliedDiscount != null) 'discountCode': _appliedDiscount!.code,
  };

  Future<void> _loadQuote() async {
    try {
      final quote = await FinanceApi.post('quote', _cart());
      if (!mounted) return;
      setState(() {
        _originalAmount = (quote['original_amount'] as num).toInt();
        _finalAmount = (quote['final_amount'] as num).toInt();
        _discountAmount = (quote['discount_amount'] as num).toInt();
        _quoteReady = true;
      });
    } catch (error) {
      if (mounted) _showErrorDialog(FinanceApi.message(error));
    }
  }

  Future<void> _loadWalletInfo() async {
    try {
      final wallet = await _walletService.getUserWallet();
      if (wallet != null && mounted) {
        WidgetSafetyUtils.safeSetState(this, () {
          _hasWalletBalance = wallet.availableBalance > 0;
          _walletBalance = wallet.availableBalance;
        });
      }
    } catch (e) {
      debugPrint('خطا در بارگذاری اطلاعات کیف پول: $e');
    }
  }

  void _onDiscountApplied(Map<String, dynamic> discountResult) {
    if (discountResult['valid'] == true) {
      setState(() {
        _appliedDiscount = DiscountCode.fromJson(
          discountResult['discount_code'] as Map<String, dynamic>,
        );
        _discountAmount = (discountResult['discount_amount'] as num?)?.toInt() ?? 0;
        _finalAmount = (discountResult['final_amount'] as num?)?.toInt() ?? _originalAmount;
      });
    }
  }

  void _onDiscountRemoved() {
    setState(() {
      _appliedDiscount = null;
      _discountAmount = 0;
      _finalAmount = _originalAmount;
      if (_selectedPaymentMethod == PaymentMethod.wallet &&
          _walletBalance < _finalAmount) {
        _selectedPaymentMethod = PaymentMethod.direct;
      }
    });
  }

  Future<void> _processPayment() async {
    if (_isProcessing || !_quoteReady) return;
    setState(() => _isProcessing = true);
    try {
      final walletCharge = widget.plan.type == PaymentPlanType.walletCharge;
      final trainer = widget.plan.type == PaymentPlanType.trainerService;
      final quote = await FinanceApi.post('quote', _cart());
      if (!mounted) return;
      final amount = (quote['final_amount'] as num).toInt();
      if (amount != _finalAmount) {
        setState(() {
          _originalAmount = (quote['original_amount'] as num).toInt();
          _finalAmount = amount;
          _discountAmount = (quote['discount_amount'] as num).toInt();
        });
        _showErrorDialog(
          'قیمت به‌روزرسانی شد؛ مبلغ جدید را بررسی و دوباره پرداخت را بزنید',
        );
        return;
      }
      final result = await FinanceApi.checkout({
        ..._cart(),
        'expectedAmountRial': _finalAmount,
      });
      if (!mounted) return;
      if (result['status'] == 'completed') {
        await _walletService.refreshUserWallet();
        if (!mounted) return;
        setState(() => _paymentSuccess = true);
        _showSuccessDialog(
          result['message']?.toString() ?? 'خرید با موفقیت ثبت شد',
        );
      } else if (result['success'] == true && result['payment_url'] is String) {
        final id = result['transaction_id'] as String;
        if (walletCharge) {
          PaymentResumeTracker.instance.track(id);
        } else {
          await PendingDirectPaymentTracker.instance.track(
            type: trainer ? 'trainer' : 'coach_plan',
            transactionId: id,
            trackId: result['trackId'].toString(),
            trainerId: widget.metadata?['trainer_id'] as String?,
          );
        }
        if (!await ExternalUrlLauncher.openPaymentUrl(
          result['payment_url'] as String,
        )) {
          await ExternalUrlLauncher.copyToClipboard(
            result['payment_url'] as String,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'لینک پرداخت کپی شد — آن را در مرورگر باز کنید',
                  textDirection: TextDirection.rtl,
                ),
              ),
            );
          }
        }
      } else {
        _showErrorDialog(
          result['error']?.toString() ??
              result['message']?.toString() ??
              'پرداخت انجام نشد',
        );
      }
    } catch (error) {
      if (mounted) _showErrorDialog(FinanceApi.message(error));
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showSuccessDialog(String message) {
    final t = context.tokens;
    WidgetSafetyUtils.safeShowDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: t.border),
          ),
          title: Text(
            'پرداخت موفق',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          content: Text(
            message,
            style: GymTypography.body.copyWith(color: t.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () {
                WidgetSafetyUtils.safePop(ctx);
                WidgetSafetyUtils.safePop(context);
              },
              child: Text(
                'باشه',
                style: GymTypography.control.copyWith(color: t.inkAccent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showErrorDialog(String message) {
    final t = context.tokens;
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: t.border),
          ),
          title: Text(
            'خطا در پرداخت',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          content: Text(
            message,
            style: GymTypography.body.copyWith(color: t.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => WidgetSafetyUtils.safePop(ctx),
              child: Text(
                'متوجه شدم',
                style: GymTypography.control.copyWith(color: t.inkAccent),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          systemOverlayStyle: context.systemOverlayStyle,
          title: Text(
            'تکمیل پرداخت',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          backgroundColor: t.bg,
          foregroundColor: t.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          centerTitle: true,
          leading: IconButton(
            icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
            onPressed: () => WidgetSafetyUtils.safePop(context),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: ReadingColumn(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildPlanInfo(t),
                const SizedBox(height: 20),
                DiscountInput(
                  originalAmount: _originalAmount,
                  onDiscountApplied: _onDiscountApplied,
                  onDiscountRemoved: _onDiscountRemoved,
                ),
                const SizedBox(height: 20),
                _buildPaymentMethods(t),
                const SizedBox(height: 20),
                PaymentSummary(
                  originalAmount: _originalAmount,
                  discountAmount: _discountAmount,
                  finalAmount: _finalAmount,
                  appliedDiscount: _appliedDiscount,
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: t.surface,
              border: Border(top: BorderSide(color: t.borderSubtle)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: ReadingColumn(child: _buildPaymentButton(t)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlanInfo(GymTokens t) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_getPlanIcon(), color: t.inkAccent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.plan.name,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
              ),
            ],
          ),
          if (widget.plan.shortDescription.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              widget.plan.shortDescription,
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
          ),
          Row(
            textDirection: TextDirection.rtl,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'مبلغ طرح',
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (widget.plan.hasDiscount) ...[
                    Text(
                      widget.plan.formattedOriginalPrice,
                      style: GymTypography.meta.tabular.copyWith(
                        color: t.textTertiary,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    widget.plan.formattedPrice,
                    style: GymTypography.heading.tabular.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentMethods(GymTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'روش پرداخت',
          style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 10),
        PaymentMethodCard(
          title: 'پرداخت آنلاین بانکی',
          subtitle: 'پرداخت امن از طریق درگاه زیبال',
          icon: LucideIcons.creditCard,
          isSelected: _selectedPaymentMethod == PaymentMethod.direct,
          onTap: () {
            setState(() {
              _selectedPaymentMethod = PaymentMethod.direct;
            });
          },
        ),
        if (_hasWalletBalance) ...[
          const SizedBox(height: 10),
          PaymentMethodCard(
            title: 'پرداخت از کیف پول',
            subtitle:
                'موجودی قابل استفاده: ${PaymentConstants.formatAmount(_walletBalance)}',
            icon: LucideIcons.wallet,
            isSelected: _selectedPaymentMethod == PaymentMethod.wallet,
            isEnabled: _walletBalance >= _finalAmount,
            onTap: () {
              setState(() {
                _selectedPaymentMethod = PaymentMethod.wallet;
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildPaymentButton(GymTokens t) {
    final isProcessing = _isProcessing && !_paymentSuccess;
    final isSuccess = _paymentSuccess;

    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton.icon(
        onPressed: isProcessing || isSuccess || !_quoteReady
            ? null
            : _processPayment,
        icon: isSuccess
            ? const Icon(LucideIcons.check, size: 20)
            : isProcessing
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: t.onAccent,
                ),
              )
            : const Icon(LucideIcons.shieldCheck, size: 18),
        label: Text(
          isSuccess
              ? 'پرداخت موفق'
              : isProcessing
              ? 'در حال انتقال به درگاه...'
              : 'پرداخت ${PaymentConstants.formatAmount(_finalAmount)}',
          style: GymTypography.control.tabular,
        ),
        style: FilledButton.styleFrom(
          backgroundColor: isSuccess ? t.success.fg : t.accent,
          foregroundColor: isSuccess ? Colors.white : t.onAccent,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  IconData _getPlanIcon() {
    switch (widget.plan.type) {
      case PaymentPlanType.aiProgram:
        return LucideIcons.brain;
      case PaymentPlanType.subscription:
        return LucideIcons.crown;
      case PaymentPlanType.trainerService:
        return LucideIcons.userCheck;
      case PaymentPlanType.walletCharge:
        return LucideIcons.wallet;
      default:
        return LucideIcons.package;
    }
  }
}
