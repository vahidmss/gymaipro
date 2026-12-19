import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/payment/services/payout_service.dart';
import 'package:gymaipro/payment/utils/payment_constants.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_payout_request_screen.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_finance_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified Trainer Finance, Escrow Pipeline & Immutable Double-Entry Ledger Console.
class TrainerFinanceTab extends StatefulWidget {
  const TrainerFinanceTab({
    super.key,
    this.onDataChanged,
  });

  final VoidCallback? onDataChanged;

  @override
  State<TrainerFinanceTab> createState() => _TrainerFinanceTabState();
}

class _TrainerFinanceTabState extends State<TrainerFinanceTab> {
  final TrainerFinanceService _financeService = TrainerFinanceService();
  final PayoutService _payoutService = PayoutService();

  bool _loading = true;
  bool _transferring = false;
  String? _error;
  String _view = 'ledger'; // ledger | escrow
  Map<String, dynamic> _overview = const <String, dynamic>{};
  TrainerLedgerResponse? _ledger;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      final trainerId = (profile?['id']?.toString()) ??
          GymBackend.instance.client.auth.currentUser?.id;
      if (trainerId == null || trainerId.isEmpty) {
        SafeSetState.call(this, () => _loading = false);
        return;
      }

      // 1 single finance overview call + immutable ledger call in parallel
      final results = await Future.wait<Object?>([
        _financeService.getTrainerFinanceOverview(trainerId),
        TrainerConsoleService.instance.getLedger(limit: 40),
      ]);
      SafeSetState.call(this, () {
        final rawOverview = results[0];
        _overview = rawOverview is Map<String, dynamic>
            ? rawOverview
            : (rawOverview is Map
                ? Map<String, dynamic>.from(rawOverview)
                : <String, dynamic>{});
        _ledger = results[1] as TrainerLedgerResponse?;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = GymErrorCopy.from(e);
        _loading = false;
      });
    }
  }

  Future<void> _openPayoutScreen() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const TrainerPayoutRequestScreen(),
      ),
    );
    if (!mounted) return;
    await _load();
    widget.onDataChanged?.call();
  }

  Future<void> _showTransferToWalletDialog(int maxWithdrawable) async {
    if (_transferring) return;
    final profile = await SimpleProfileService.getCurrentProfile();
    final trainerId = (profile?['id']?.toString()) ??
        GymBackend.instance.client.auth.currentUser?.id;
    if (trainerId == null || trainerId.isEmpty || !mounted) return;

    final toman = await showDialog<int>(
      context: context,
      builder: (_) => _TransferToWalletDialog(maxWithdrawable: maxWithdrawable),
    );
    if (toman == null || toman <= 0 || !mounted) return;

    _transferring = true;
    try {
      final result = await _payoutService.transferEarningsToPersonalWallet(
        trainerId: trainerId,
        amount: toman * 10,
      );
      if (!mounted) return;
      if (result['success'] == true) {
        await _load();
        widget.onDataChanged?.call();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (result['message'] as String?) ?? 'انتقال با موفقیت انجام شد',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              (result['error'] as String?) ?? 'خطا در انتقال',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            GymErrorCopy.from(e),
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
    } finally {
      _transferring = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    if (_loading && _overview.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28),
        children: const [
          TrainerSkeletonBox(height: 82, radius: 18),
          SizedBox(height: 14),
          TrainerSkeletonBox(height: 148, radius: 18),
          SizedBox(height: 14),
          TrainerSkeletonBox(height: 180, radius: 16),
        ],
      );
    }
    if (_error != null && _overview.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(horizontal),
          child: TrainerErrorPanel(message: _error!, onRetry: _load),
        ),
      );
    }

    final withdrawable = (_overview['withdrawable'] as int?) ?? 0;
    final pendingProgram = (_overview['pendingProgram'] as int?) ?? 0;
    final inEditWindow = (_overview['inEditWindow'] as int?) ?? 0;
    final onHold = (_overview['onHold'] as int?) ?? 0;
    final frozen = (_overview['frozen'] as int?) ?? 0;
    final lifetimeNet = (_overview['lifetimeNetEarnings'] as int?) ?? 0;
    final commissionPct =
        (_overview['commissionPercentage'] as num?)?.toDouble() ?? 0.0;
    final monthly = (_overview['monthly'] as Map<String, int>?) ??
        const <String, int>{};
    final allEarnings = (_overview['allEarnings'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    final ledgerItems = _ledger?.items ?? const <TrainerLedgerItem>[];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          TrainerModuleHero(
            title: 'مالی، امانت و تسویه',
            subtitle:
                'موجودی قابل برداشت، چرخه آزادسازی امانت و دفتر کل تراکنش‌های مربی',
            icon: LucideIcons.wallet,
            badgeLabel:
                'کارمزد ${TrainerConsoleFormat.toPersianDigits(commissionPct.toStringAsFixed(0))}٪',
            badgeTone: TrainerTone.neutral,
            onRefresh: _load,
          ),
          const SizedBox(height: 14),

          // Hero Balance Card
          TrainerPanel(
            borderColor: p.accentBorder,
            backgroundColor: Color.alphaBlend(
              p.accentSoft.withValues(alpha: 0.45),
              p.surface,
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(
                      'موجودی قابل برداشت',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    TrainerStatusPill(
                      label:
                          'کل درآمد خالص: ${TrainerConsoleFormat.tomanFromRial(lifetimeNet)}',
                      tone: TrainerTone.brand,
                      compact: true,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  TrainerConsoleFormat.tomanFromRial(withdrawable),
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                    fontFeatures: TrainerConsoleFormat.tabularFigures,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _openPayoutScreen,
                        style: FilledButton.styleFrom(
                          backgroundColor: p.accent,
                          foregroundColor: p.onAccent,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        icon: const Icon(LucideIcons.landmark, size: 16),
                        label: const Text(
                          'درخواست تسویه بانکی',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: withdrawable > 0
                            ? () => _showTransferToWalletDialog(withdrawable)
                            : null,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.textPrimary,
                          side: BorderSide(color: p.border),
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        icon: const Icon(LucideIcons.arrowLeftRight, size: 15),
                        label: const Text(
                          'انتقال به کیف پول',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Escrow Pipeline Grid
          const TrainerSectionHeader(
            title: 'چرخه امانت و آزادسازی',
            subtitle: 'تفکیک مبالغ در حال انتظار تحویل، مهلت ویرایش و نگهداری',
            icon: LucideIcons.shieldCheck,
          ),
          const SizedBox(height: 10),
          TrainerResponsiveGrid(
            mobileColumns: 2,
            children: [
              TrainerMetricCard(
                label: 'در انتظار برنامه',
                value: TrainerConsoleFormat.tomanFromRial(
                  pendingProgram,
                  withUnit: false,
                ),
                icon: LucideIcons.clock,
                tone: TrainerTone.warning,
                caption: 'تومان · پس از تحویل آزاد می‌شود',
              ),
              TrainerMetricCard(
                label: 'مهلت ویرایش',
                value: TrainerConsoleFormat.tomanFromRial(
                  inEditWindow,
                  withUnit: false,
                ),
                icon: LucideIcons.pencilLine,
                tone: TrainerTone.info,
                caption: 'تومان · بازه ۳ روزه اصلاح',
              ),
              TrainerMetricCard(
                label: 'در حال نگهداری',
                value: TrainerConsoleFormat.tomanFromRial(
                  onHold,
                  withUnit: false,
                ),
                icon: LucideIcons.lock,
                tone: TrainerTone.violet,
                caption: 'تومان · در آستانه آزادسازی',
              ),
              TrainerMetricCard(
                label: 'مسدود / بررسی',
                value: TrainerConsoleFormat.tomanFromRial(
                  frozen,
                  withUnit: false,
                ),
                icon: LucideIcons.shieldAlert,
                tone: frozen > 0 ? TrainerTone.danger : TrainerTone.neutral,
                caption: 'تومان',
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Monthly Revenue Chart
          if (monthly.isNotEmpty) ...[
            const TrainerSectionHeader(
              title: 'روند درآمد ماهانه',
              subtitle: 'تومان بر اساس ماه‌های اخیر',
              icon: LucideIcons.barChart3,
            ),
            const SizedBox(height: 10),
            TrainerPanel(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
              child: SizedBox(
                height: 170,
                child: _MonthlyBarChart(monthly: monthly),
              ),
            ),
            const SizedBox(height: 18),
          ],

          // Toggle between Ledger & Escrow details
          TrainerFilterStrip(
            selected: _view,
            onSelected: (v) => SafeSetState.call(this, () => _view = v),
            options: [
              TrainerFilterOption(
                value: 'ledger',
                label: 'دفتر کل تراکنش‌ها',
                count: ledgerItems.length,
              ),
              TrainerFilterOption(
                value: 'escrow',
                label: 'جزئیات سفارش‌های مالی',
                count: allEarnings.length,
                tone: TrainerTone.info,
              ),
            ],
          ),
          const SizedBox(height: 12),

          if (_view == 'ledger') ...[
            if (ledgerItems.isEmpty)
              const TrainerEmptyPanel(
                icon: LucideIcons.bookOpen,
                title: 'تراکنشی در دفتر کل ثبت نشده است',
                subtitle:
                    'آزادسازی امانت، انتقال به کیف پول و تسویه‌های بانکی اینجا با موجودی قبل و بعد ثبت می‌شوند.',
              )
            else
              TrainerPanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < ledgerItems.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: p.borderSubtle),
                      _LedgerEntryRow(entry: ledgerItems[i]),
                    ],
                  ],
                ),
              ),
          ] else ...[
            if (allEarnings.isEmpty)
              const TrainerEmptyPanel(
                icon: LucideIcons.receipt,
                title: 'سابقه درآمدی ثبت نشده است',
                subtitle: 'سفارش‌های تکمیل‌شده شاگردان اینجا لیست می‌شوند.',
              )
            else
              TrainerPanel(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < allEarnings.length; i++) ...[
                      if (i > 0) Divider(height: 1, color: p.borderSubtle),
                      _EscrowEarningRow(item: allEarnings[i]),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MonthlyBarChart extends StatelessWidget {
  const _MonthlyBarChart({required this.monthly});

  final Map<String, int> monthly;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final entries = monthly.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final recent = entries.length > 6 ? entries.sublist(entries.length - 6) : entries;
    final maxVal = recent
        .map((e) => (e.value / 10).abs())
        .fold<double>(1, (a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        maxY: maxVal * 1.18,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.borderSubtle, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, _) {
                final idx = val.toInt();
                if (idx < 0 || idx >= recent.length) return const SizedBox.shrink();
                final key = recent[idx].key;
                final shortKey = key.length >= 7 ? key.substring(5, 7) : key;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    TrainerConsoleFormat.toPersianDigits(shortKey),
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 10.5,
                      color: p.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < recent.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: (recent[i].value / 10).abs(),
                  color: p.accent,
                  width: 18,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LedgerEntryRow extends StatelessWidget {
  const _LedgerEntryRow({required this.entry});

  final TrainerLedgerItem entry;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final isCredit = entry.amountRial >= 0;
    final tone = isCredit ? TrainerTone.success : TrainerTone.info;
    final label = switch (entry.type) {
      'ESCROW_RELEASE' => 'آزادسازی امانت',
      'PAYOUT_COMPLETE' => 'تسویه بانکی',
      'WALLET_TRANSFER' => 'انتقال به کیف پول',
      'ADMIN_REFUND' => 'بازگشت وجه',
      _ => entry.type,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.tone(tone).bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.tone(tone).border),
            ),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(
                isCredit ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                size: 16,
                color: p.tone(tone).fg,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'مانده پس از تراکنش: ${TrainerConsoleFormat.tomanFromRial(entry.balanceAfterRial)}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isCredit ? '+' : '-'}${TrainerConsoleFormat.tomanFromRial(entry.amountRial.abs())}',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: p.tone(tone).fg,
                  fontFeatures: TrainerConsoleFormat.tabularFigures,
                ),
              ),
              Text(
                TrainerConsoleFormat.jalaliDate(entry.createdAt),
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 10.5,
                  color: p.textTertiary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EscrowEarningRow extends StatelessWidget {
  const _EscrowEarningRow({required this.item});

  final Map<String, dynamic> item;

  String _resolveBuyerName(Map<String, dynamic> item) {
    final buyer = item['buyer'];
    if (buyer is Map) {
      final full = (buyer['full_name'] as String?)?.trim() ??
          (buyer['display_name'] as String?)?.trim() ??
          '';
      if (full.isNotEmpty) return full;
      final first = (buyer['first_name'] as String?)?.trim() ?? '';
      final last = (buyer['last_name'] as String?)?.trim() ?? '';
      final combined = '$first $last'.trim();
      if (combined.isNotEmpty) return combined;
      final username = (buyer['username'] as String?)?.trim() ?? '';
      if (username.isNotEmpty) return username;
    }
    final flat = (item['athlete_name'] as String?)?.trim() ??
        (item['buyer_name'] as String?)?.trim() ??
        '';
    return flat.isNotEmpty ? flat : 'شاگرد';
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final amount = (item['trainer_amount_rial'] as num?)?.toInt() ??
        (item['amount'] as num?)?.toInt() ??
        0;
    final label = (item['status_label'] as String?) ??
        (item['status'] as String?) ??
        'نامشخص';
    final athleteName = _resolveBuyerName(item);
    final service = TrainerConsoleFormat.serviceLabel(
      item['service_type'] as String?,
    );
    final status = (item['status'] as String?) ?? '';
    final tone = switch (status) {
      'withdrawable' || 'settled' => TrainerTone.success,
      'frozen' => TrainerTone.danger,
      'in_platform' => TrainerTone.warning,
      _ => TrainerTone.info,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$athleteName · $service',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                TrainerStatusPill(label: label, tone: tone, compact: true),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            TrainerConsoleFormat.tomanFromRial(amount),
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
              fontFeatures: TrainerConsoleFormat.tabularFigures,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferToWalletDialog extends StatefulWidget {
  const _TransferToWalletDialog({required this.maxWithdrawable});

  final int maxWithdrawable;

  @override
  State<_TransferToWalletDialog> createState() =>
      _TransferToWalletDialogState();
}

class _TransferToWalletDialogState extends State<_TransferToWalletDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _normalizeDigits(String raw) {
    const fa = '۰۱۲۳۴۵۶۷۸۹';
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final code in raw.runes) {
      final ch = String.fromCharCode(code);
      final faIdx = fa.indexOf(ch);
      if (faIdx >= 0) {
        buf.write(faIdx);
        continue;
      }
      final arIdx = ar.indexOf(ch);
      if (arIdx >= 0) {
        buf.write(arIdx);
        continue;
      }
      if (code >= 48 && code <= 57) buf.write(ch);
    }
    return buf.toString();
  }

  void _submit() {
    final normalized = _normalizeDigits(_controller.text);
    final toman = int.tryParse(normalized);
    if (toman == null || toman <= 0) {
      setState(() => _errorText = 'مبلغ معتبری به تومان وارد کنید.');
      return;
    }
    if (toman * 10 > widget.maxWithdrawable) {
      setState(
        () => _errorText =
            'مبلغ بیشتر از موجودی قابل برداشت (${PaymentConstants.formatAmount(widget.maxWithdrawable)}) است.',
      );
      return;
    }
    Navigator.of(context).pop(toman);
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
        title: Text(
          'انتقال به کیف پول شخصی',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'حداکثر قابل انتقال: ${PaymentConstants.formatAmount(widget.maxWithdrawable)}',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.number,
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              decoration: InputDecoration(
                labelText: 'مبلغ (تومان)',
                hintText: 'مثلاً ۵۰۰۰۰۰',
                errorText: _errorText,
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: _submit,
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
            ),
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
  }
}
