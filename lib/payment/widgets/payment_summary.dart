import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/payment/models/discount_code.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';

class PaymentSummary extends StatelessWidget {
  const PaymentSummary({
    required this.originalAmount,
    required this.discountAmount,
    required this.finalAmount,
    super.key,
    this.appliedDiscount,
  });

  final int originalAmount;
  final int discountAmount;
  final int finalAmount;
  final DiscountCode? appliedDiscount;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pct = originalAmount > 0
        ? ((discountAmount / originalAmount) * 100).round()
        : 0;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'خلاصه پرداخت',
            style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 12),
          _SummaryRow(
            label: 'مبلغ طرح',
            amount: PaymentConstants.formatAmount(originalAmount),
          ),
          if (discountAmount > 0) ...[
            const SizedBox(height: 8),
            _SummaryRow(
              label: appliedDiscount != null
                  ? 'تخفیف (${appliedDiscount!.code})'
                  : 'تخفیف',
              amount: '- ${PaymentConstants.formatAmount(discountAmount)}',
              amountColor: t.success.fg,
            ),
            if (pct > 0) ...[
              const SizedBox(height: 4),
              Text(
                '${GymNumbers.percent(pct)} صرفه‌جویی روی این سفارش',
                style: GymTypography.meta.tabular.copyWith(color: t.success.fg),
              ),
            ],
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
          ),
          _SummaryRow(
            label: 'مبلغ قابل پرداخت',
            amount: PaymentConstants.formatAmount(finalAmount),
            emphasized: true,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.amount,
    this.amountColor,
    this.emphasized = false,
  });

  final String label;
  final String amount;
  final Color? amountColor;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      textDirection: TextDirection.rtl,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: (emphasized ? GymTypography.bodyStrong : GymTypography.meta)
              .copyWith(color: emphasized ? t.textPrimary : t.textSecondary),
        ),
        Text(
          amount,
          style: (emphasized ? GymTypography.heading : GymTypography.bodyStrong)
              .tabular
              .copyWith(
                color: amountColor ?? (emphasized ? t.inkAccent : t.textPrimary),
              ),
        ),
      ],
    );
  }
}
