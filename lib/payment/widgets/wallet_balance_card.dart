import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/payment/models/wallet.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// کارت موجودی فلزی کربن آهنی و طلای قهرمانی — هویت یکپارچه کیف پول در هر دو تم تاریک و روشن.
class WalletBalanceCard extends StatelessWidget {
  const WalletBalanceCard({
    required this.wallet,
    super.key,
    this.onCharge,
    this.onViewHistory,
  });

  final Wallet wallet;
  final VoidCallback? onCharge;
  final VoidCallback? onViewHistory;

  static const _goldAccent = Color(0xFFF2B738);
  static const _goldInk = Color(0xFFF5C249);
  static const _obsidianInk = Color(0xFF0A0906);
  static const _heroWhite = Color(0xFFF5F4EF);
  static const _heroMuted = Color(0xFFA4A8B0);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 18.h),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Color(0xFF191C24),
            Color(0xFF101217),
            Color(0xFF0A0B0E),
          ],
          stops: [0.0, 0.52, 1.0],
        ),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: t.isDark ? const Color(0x52F2B738) : const Color(0x66C79221),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.36 : 0.14),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0x24F2B738),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0x52F2B738)),
                ),
                child: const Icon(
                  LucideIcons.wallet,
                  size: 17,
                  color: _goldInk,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'موجودی کیف پول',
                style: GymTypography.metaStrong.copyWith(color: _heroMuted),
              ),
              const Spacer(),
              Text(
                'GymAI Pay',
                style: GymTypography.consoleDenseStrong.copyWith(
                  color: _goldInk.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Text(
            PaymentConstants.formatAmount(wallet.availableBalance),
            style: GymTypography.kpiHero.copyWith(
              fontSize: 32.sp,
              height: 1.1,
              color: _heroWhite,
            ),
          ),
          if (wallet.blockedBalance > 0) ...[
            SizedBox(height: 10.h),
            Row(
              children: [
                Icon(
                  LucideIcons.lock,
                  size: 14.sp,
                  color: _goldInk,
                ),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    '${PaymentConstants.formatAmount(wallet.blockedBalance)} مسدود',
                    style: GymTypography.meta.tabular.copyWith(
                      color: _heroMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (onCharge != null) ...[
            SizedBox(height: 20.h),
            SizedBox(
              height: 46.h,
              child: FilledButton.icon(
                onPressed: onCharge,
                icon: Icon(LucideIcons.plus, size: 18.sp),
                label: Text(
                  'شارژ کیف پول',
                  style: GymTypography.control.copyWith(color: _obsidianInk),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _goldAccent,
                  foregroundColor: _obsidianInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13.r),
                  ),
                ),
              ),
            ),
          ],
          if (onViewHistory != null) ...[
            SizedBox(height: 6.h),
            TextButton(
              onPressed: onViewHistory,
              style: TextButton.styleFrom(
                foregroundColor: _goldInk,
                padding: EdgeInsets.symmetric(vertical: 4.h),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'تاریخچه تراکنش‌ها',
                    style: GymTypography.metaStrong.copyWith(color: _goldInk),
                  ),
                  SizedBox(width: 4.w),
                  Icon(LucideIcons.chevronLeft, size: 16.sp, color: _goldInk),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
