import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/referral_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه راهنمای دعوت دوستان — ساختار تخت تک‌لایه با اعداد فارسی جدولی.
class ReferralGuideScreen extends StatefulWidget {
  const ReferralGuideScreen({super.key});

  @override
  State<ReferralGuideScreen> createState() => _ReferralGuideScreenState();
}

class _ReferralGuideScreenState extends State<ReferralGuideScreen> {
  String? _myUsername;
  int _totalReferrals = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (!mounted) return;
      if (profile != null) {
        setState(() {
          _myUsername = profile['username'] as String?;
          _totalReferrals = (profile['total_referrals'] as int?) ?? 0;
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }

      final referralService = ReferralService();
      final referrals = await referralService.getTotalReferrals();
      if (!mounted) return;
      setState(() => _totalReferrals = referrals);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _copyReferralCode() async {
    if (_myUsername == null || _myUsername!.isEmpty) return;

    await Clipboard.setData(ClipboardData(text: _myUsername!));
    if (!mounted) return;
    final t = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'کد معرف کپی شد: $_myUsername',
          style: GymTypography.body.copyWith(color: t.textPrimary),
        ),
        backgroundColor: t.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: t.accentBorder),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  int get _unlockedMilestones {
    if (_totalReferrals >= 30) return 4;
    if (_totalReferrals >= 10) return 3;
    if (_totalReferrals >= 3) return 2;
    if (_totalReferrals >= 1) return 1;
    return 0;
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
            'دعوت دوستان',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          backgroundColor: t.bg,
          foregroundColor: t.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
          ),
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(color: t.accent))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ReadingColumn(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildReferralCodeBand(t),
                      const SizedBox(height: 16),
                      _buildStatsStrip(t),
                      const SizedBox(height: 24),
                      _buildGuideSection(t),
                      const SizedBox(height: 24),
                      _buildBenefitsSection(t),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildReferralCodeBand(GymTokens t) {
    final hasCode = _myUsername != null && _myUsername!.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.accentBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'کد معرف شما',
            style: GymTypography.metaStrong.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: 8),
          if (hasCode) ...[
            Text(
              _myUsername!,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              style: GymTypography.heroDisplay.tabular.copyWith(
                color: t.inkAccent,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'این کد را برای دوستان خود بفرستید تا هنگام ثبت‌نام وارد کنند.',
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 46,
              child: FilledButton.icon(
                onPressed: _copyReferralCode,
                style: FilledButton.styleFrom(
                  backgroundColor: t.accent,
                  foregroundColor: t.onAccent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: GymTypography.control,
                ),
                icon: const Icon(LucideIcons.copy, size: 18),
                label: const Text('کپی کد معرف'),
              ),
            ),
          ] else
            Text(
              'نام کاربری شما هنوز تنظیم نشده است.',
              style: GymTypography.body.copyWith(color: t.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _buildStatsStrip(GymTokens t) {
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: IntrinsicHeight(
        child: Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
              child: _StatCell(
                label: 'دعوت‌های موفق',
                value: GymNumbers.integer(_totalReferrals),
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: t.borderSubtle),
            Expanded(
              child: _StatCell(
                label: 'دستاوردهای بازشده',
                value: GymNumbers.integer(_unlockedMilestones),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuideSection(GymTokens t) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'نحوه دعوت دوستان',
          style: GymTypography.heading.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 14),
        _GuideStep(
          number: 1,
          title: 'کد معرف خود را کپی کنید',
          description:
              'کد معرف همان نام کاربری شما است و با یک لمس کپی می‌شود.',
        ),
        Divider(height: 24, thickness: 1, color: t.borderSubtle),
        _GuideStep(
          number: 2,
          title: 'کد را برای دوستان خود ارسال کنید',
          description:
              'کد را از طریق پیام‌رسان یا شبکه‌های اجتماعی با دوستانتان به اشتراک بگذارید.',
        ),
        Divider(height: 24, thickness: 1, color: t.borderSubtle),
        _GuideStep(
          number: 3,
          title: 'امتیاز لیگ دریافت کنید',
          description:
              'پس از وارد کردن نام کاربری شما در بخش «کد معرف» هنگام ثبت‌نام، امتیاز به حساب شما افزوده می‌شود.',
        ),
      ],
    );
  }

  Widget _buildBenefitsSection(GymTokens t) {
    final rows = <(String, String)>[
      ('دعوت ${GymNumbers.integer(1)} نفر', '${GymNumbers.integer(30)} امتیاز لیگ'),
      (
        'دعوت ${GymNumbers.integer(3)} نفر',
        '${GymNumbers.integer(80)} امتیاز · دستاورد نقره‌ای',
      ),
      (
        'دعوت ${GymNumbers.integer(10)} نفر',
        '${GymNumbers.integer(200)} امتیاز · دستاورد طلایی',
      ),
      (
        'دعوت ${GymNumbers.integer(30)} نفر',
        '${GymNumbers.integer(500)} امتیاز · دستاورد پلاتینی',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'پاداش دعوت‌ها',
          style: GymTypography.heading.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 14,
                    endIndent: 14,
                    color: t.borderSubtle,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Icon(
                        LucideIcons.circleCheck,
                        size: 18,
                        color: t.inkAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          style: GymTypography.body.tabular.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        rows[i].$2,
                        style: GymTypography.metaStrong.tabular.copyWith(
                          color: t.inkAccent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      child: Column(
        children: [
          Text(
            value,
            style: GymTypography.heading.tabular.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  const _GuideStep({
    required this.number,
    required this.title,
    required this.description,
  });

  final int number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: t.accentSoft,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              GymNumbers.integer(number),
              style: GymTypography.metaStrong.tabular.copyWith(
                color: t.inkAccent,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
