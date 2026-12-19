import 'package:flutter/material.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/screens/admin_app_access_control_screen.dart';
import 'package:gymaipro/admin/screens/admin_crash_reports_screen.dart';
import 'package:gymaipro/admin/screens/admin_exercise_sync_screen.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified System Ops Console:
/// 0 = Live System Health, 1 = Access Control & Flags, 2 = Platform Crash Reports, 3 = Exercise Sync.
class AdminSystemOpsHub extends StatefulWidget {
  const AdminSystemOpsHub({
    super.key,
    this.initialSubTab = 0,
    this.tabRequestSeq = 0,
    this.health,
    this.kpis,
    this.onRefreshSummary,
  });

  final int initialSubTab;
  final int tabRequestSeq;
  final AdminSystemHealth? health;
  final AdminKpis? kpis;
  final Future<void> Function()? onRefreshSummary;

  @override
  State<AdminSystemOpsHub> createState() => _AdminSystemOpsHubState();
}

class _AdminSystemOpsHubState extends State<AdminSystemOpsHub>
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
  void didUpdateWidget(covariant AdminSystemOpsHub oldWidget) {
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
              Tab(text: 'سلامت سرویس'),
              Tab(text: 'کنترل دسترسی اپ'),
              Tab(text: 'گزارش کرش‌ها'),
              Tab(text: 'همگام‌سازی تمرین‌ها'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _SystemHealthTab(
                health: widget.health,
                kpis: widget.kpis,
                onRefresh: widget.onRefreshSummary,
              ),
              const AdminAppAccessControlScreen(),
              const AdminCrashReportsScreen(),
              const AdminExerciseSyncScreen(),
            ],
          ),
        ),
      ],
    );
  }
}

class _SystemHealthTab extends StatelessWidget {
  const _SystemHealthTab({this.health, this.kpis, this.onRefresh});

  final AdminSystemHealth? health;
  final AdminKpis? kpis;
  final Future<void> Function()? onRefresh;

  String _formatUptime(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h >= 24) {
      final d = h ~/ 24;
      return '${TrainerConsoleFormat.count(d)} روز و ${TrainerConsoleFormat.count(h % 24)} ساعت';
    }
    return '${TrainerConsoleFormat.count(h)} ساعت و ${TrainerConsoleFormat.count(m)} دقیقه';
  }

  @override
  Widget build(BuildContext context) {
    final h = health;
    final k = kpis;
    return RefreshIndicator(
      onRefresh: () async => onRefresh?.call(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
        children: [
          TrainerModuleHero(
            title: 'سلامت زیرساخت و سرویس‌ها',
            subtitle:
                'پایش لحظه‌ای دیتابیس PostgreSQL، مصرف حافظه سرور NestJS و صف‌های عملیاتی',
            icon: LucideIcons.server,
            badgeLabel: h?.databaseOk == false ? 'اختلال' : 'عملیاتی و سالم',
            badgeTone: h?.databaseOk == false
                ? TrainerTone.danger
                : TrainerTone.success,
            onRefresh: () => onRefresh?.call(),
          ),
          const SizedBox(height: 16),
          TrainerResponsiveGrid(
            mobileColumns: 2,
            children: [
              TrainerMetricCard(
                label: 'پینگ دیتابیس',
                value: h != null
                    ? '${TrainerConsoleFormat.count(h.databaseLatencyMs)} ms'
                    : '—',
                icon: LucideIcons.database,
                tone: (h?.databaseLatencyMs ?? 0) < 120
                    ? TrainerTone.success
                    : TrainerTone.warning,
                caption: 'PostgreSQL + Prisma',
              ),
              TrainerMetricCard(
                label: 'آپتایم سرور',
                value: h != null ? _formatUptime(h.uptimeSeconds) : '—',
                icon: LucideIcons.clock,
                tone: TrainerTone.info,
                caption: h?.nodeVersion ?? '',
              ),
              TrainerMetricCard(
                label: 'مصرف حافظه Heap',
                value: h != null
                    ? '${TrainerConsoleFormat.count(h.heapUsedMb)} MB'
                    : '—',
                icon: LucideIcons.cpu,
                tone: TrainerTone.brand,
                caption: h != null
                    ? 'RSS: ${TrainerConsoleFormat.count(h.rssMb)} MB'
                    : null,
              ),
              TrainerMetricCard(
                label: 'کرش‌های باز کل اپ',
                value: TrainerConsoleFormat.count(k?.openCrashesTotal ?? 0),
                icon: LucideIcons.bug,
                tone: (k?.openCrashesTotal ?? 0) > 0
                    ? TrainerTone.danger
                    : TrainerTone.success,
                caption:
                    '۲۴ ساعت اخیر: ${TrainerConsoleFormat.count(k?.crashes24hCount ?? 0)}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
