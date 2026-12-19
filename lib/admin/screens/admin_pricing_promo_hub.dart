import 'package:flutter/material.dart';
import 'package:gymaipro/admin/screens/admin_ai_plan_prices_screen.dart';
import 'package:gymaipro/admin/screens/admin_commission_settings_screen.dart';
import 'package:gymaipro/admin/screens/admin_discount_codes_screen.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';

/// Unified Pricing, Commissions & Promotions Console:
/// 0 = Discount Codes, 1 = Commission & Escrow Rules, 2 = AI Plan Prices.
class AdminPricingPromoHub extends StatefulWidget {
  const AdminPricingPromoHub({
    super.key,
    this.initialSubTab = 0,
    this.tabRequestSeq = 0,
  });

  final int initialSubTab;
  final int tabRequestSeq;

  @override
  State<AdminPricingPromoHub> createState() => _AdminPricingPromoHubState();
}

class _AdminPricingPromoHubState extends State<AdminPricingPromoHub>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 2),
    );
  }

  @override
  void didUpdateWidget(covariant AdminPricingPromoHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      _tabController.animateTo(widget.initialSubTab.clamp(0, 2));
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
              Tab(text: 'کدهای تخفیف'),
              Tab(text: 'کمیسیون و امانت'),
              Tab(text: 'تعرفه هوش مصنوعی'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              AdminDiscountCodesScreen(),
              AdminCommissionSettingsScreen(),
              AdminAiPlanPricesScreen(),
            ],
          ),
        ),
      ],
    );
  }
}
