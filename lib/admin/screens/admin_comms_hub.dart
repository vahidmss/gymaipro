import 'package:flutter/material.dart';
import 'package:gymaipro/admin/screens/admin_announcements_screen.dart';
import 'package:gymaipro/admin/screens/admin_broadcast_screen.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';

/// Unified Communications Console:
/// 0 = Push / In-App Broadcast (with Type-to-Confirm blast protection), 1 = In-App Announcements.
class AdminCommsHub extends StatefulWidget {
  const AdminCommsHub({
    super.key,
    this.initialSubTab = 0,
    this.tabRequestSeq = 0,
  });

  final int initialSubTab;
  final int tabRequestSeq;

  @override
  State<AdminCommsHub> createState() => _AdminCommsHubState();
}

class _AdminCommsHubState extends State<AdminCommsHub>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 1),
    );
  }

  @override
  void didUpdateWidget(covariant AdminCommsHub oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSubTab != oldWidget.initialSubTab ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      _tabController.animateTo(widget.initialSubTab.clamp(0, 1));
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
              Tab(text: 'ارسال همگانی'),
              Tab(text: 'اخبار و بنرهای داخل اپ'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: const [
              AdminBroadcastScreen(),
              AdminAnnouncementsScreen(),
            ],
          ),
        ),
      ],
    );
  }
}
