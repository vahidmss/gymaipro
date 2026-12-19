import 'package:flutter/material.dart';
import 'package:gymaipro/admin/screens/admin_financial_screen.dart';
import 'package:gymaipro/admin/screens/admin_payments_screen.dart';
import 'package:gymaipro/admin/screens/admin_payout_requests_screen.dart';
import 'package:gymaipro/admin/screens/admin_trainer_escrow_screen.dart';
import 'package:gymaipro/admin/screens/admin_wallet_actions_screen.dart';
import 'package:gymaipro/admin/screens/admin_wallets_screen.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/utils/safe_set_state.dart';

/// Unified FinOps Console consolidating 6 fragmented money screens into 4 crisp tabs:
/// 0 = Overview & Payments, 1 = Payout Requests, 2 = Trainer Escrow, 3 = Wallets & Ledger.
class AdminFinOpsHub extends StatefulWidget {
  const AdminFinOpsHub({
    super.key,
    this.initialSubTab = 0,
    this.tabRequestSeq = 0,
    this.onDataChanged,
  });

  final int initialSubTab;
  final int tabRequestSeq;
  final VoidCallback? onDataChanged;

  @override
  State<AdminFinOpsHub> createState() => _AdminFinOpsHubState();
}

class _AdminFinOpsHubState extends State<AdminFinOpsHub>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 3),
    );
  }

  @override
  void didUpdateWidget(covariant AdminFinOpsHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      _tabController.animateTo(widget.initialSubTab.clamp(0, 3));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(bottom: BorderSide(color: p.border)),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: p.accent,
            unselectedLabelColor: p.textSecondary,
            indicatorColor: p.accent,
            labelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
            unselectedLabelStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
            tabs: const [
              Tab(text: 'گزارش و پرداخت‌ها'),
              Tab(text: 'درخواست‌های برداشت'),
              Tab(text: 'امانی مربیان'),
              Tab(text: 'کیف پول و گردش'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              const _FinanceAndPaymentsTab(),
              AdminPayoutRequestsScreen(onDataChanged: widget.onDataChanged),
              AdminTrainerEscrowScreen(onDataChanged: widget.onDataChanged),
              const _WalletsAndActionsTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class _FinanceAndPaymentsTab extends StatefulWidget {
  const _FinanceAndPaymentsTab();

  @override
  State<_FinanceAndPaymentsTab> createState() => _FinanceAndPaymentsTabState();
}

class _FinanceAndPaymentsTabState extends State<_FinanceAndPaymentsTab> {
  String _mode = 'report';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TrainerFilterStrip(
            selected: _mode,
            onSelected: (v) => SafeSetState.call(this, () => _mode = v),
            options: const [
              TrainerFilterOption(value: 'report', label: 'گزارش مالی کلان'),
              TrainerFilterOption(
                value: 'payments',
                label: 'فهرست پرداخت‌ها و استرداد',
                tone: TrainerTone.info,
              ),
            ],
          ),
        ),
        Expanded(
          child: _mode == 'report'
              ? const AdminFinancialScreen()
              : const AdminPaymentsScreen(),
        ),
      ],
    );
  }
}

class _WalletsAndActionsTab extends StatefulWidget {
  const _WalletsAndActionsTab();

  @override
  State<_WalletsAndActionsTab> createState() => _WalletsAndActionsTabState();
}

class _WalletsAndActionsTabState extends State<_WalletsAndActionsTab> {
  String _mode = 'wallets';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TrainerFilterStrip(
            selected: _mode,
            onSelected: (v) => SafeSetState.call(this, () => _mode = v),
            options: const [
              TrainerFilterOption(value: 'wallets', label: 'کیف پول کاربران'),
              TrainerFilterOption(
                value: 'actions',
                label: 'گردش عملیات دستی کیف پول',
                tone: TrainerTone.warning,
              ),
            ],
          ),
        ),
        Expanded(
          child: _mode == 'wallets'
              ? const AdminWalletsScreen()
              : const AdminWalletActionsScreen(),
        ),
      ],
    );
  }
}
