import 'package:flutter/material.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum AdminConsoleSection {
  overview,
  approvals,
  users,
  chats,
  finops,
  pricing,
  comms,
  audit,
  system,
}

enum AdminNavGroup {
  command('فرماندهی و نظارت'),
  people('کاربران و ایمنی'),
  finance('مالی و قیمت‌گذاری'),
  platform('ارتباطات، ممیزی و سیستم');

  const AdminNavGroup(this.label);
  final String label;
}

class AdminNavDestination {
  const AdminNavDestination({
    required this.section,
    required this.label,
    required this.icon,
    required this.group,
    this.badgeCount = 0,
    this.badgeTone = TrainerTone.danger,
  });

  final AdminConsoleSection section;
  final String label;
  final IconData icon;
  final AdminNavGroup group;
  final int badgeCount;
  final TrainerTone badgeTone;
}

/// Maps legacy positional indices (0..21) from old AdminDashboardScreen so
/// existing deep-links (`payoutRequestsIndex=16`, `accessControlIndex=20`, etc.)
/// land on the exact consolidated console and inner sub-tab.
abstract final class AdminLegacyRouteMapper {
  static ({AdminConsoleSection section, int subTab}) mapIndex(int index) {
    return switch (index) {
      0 => (section: AdminConsoleSection.overview, subTab: 0),
      1 => (section: AdminConsoleSection.users, subTab: 0),
      2 => (section: AdminConsoleSection.approvals, subTab: 3),
      3 => (section: AdminConsoleSection.users, subTab: 1),
      4 => (section: AdminConsoleSection.finops, subTab: 0),
      5 => (section: AdminConsoleSection.finops, subTab: 3),
      6 => (section: AdminConsoleSection.pricing, subTab: 0),
      7 => (section: AdminConsoleSection.chats, subTab: 1),
      8 => (section: AdminConsoleSection.chats, subTab: 0),
      9 => (section: AdminConsoleSection.approvals, subTab: 3),
      10 => (section: AdminConsoleSection.finops, subTab: 0),
      11 => (section: AdminConsoleSection.finops, subTab: 2),
      12 => (section: AdminConsoleSection.finops, subTab: 3),
      13 => (section: AdminConsoleSection.approvals, subTab: 0),
      14 => (section: AdminConsoleSection.pricing, subTab: 1),
      15 => (section: AdminConsoleSection.pricing, subTab: 2),
      16 => (section: AdminConsoleSection.finops, subTab: 1), // payoutRequestsIndex
      17 => (section: AdminConsoleSection.comms, subTab: 0),
      18 => (section: AdminConsoleSection.comms, subTab: 1),
      19 => (section: AdminConsoleSection.system, subTab: 3),
      20 => (section: AdminConsoleSection.system, subTab: 1), // accessControlIndex
      21 => (section: AdminConsoleSection.system, subTab: 2),
      _ => (section: AdminConsoleSection.overview, subTab: 0),
    };
  }
}

class AdminChromeScope extends InheritedWidget {
  const AdminChromeScope({
    required this.inShell,
    required this.onNavigate,
    required super.child,
    super.key,
  });

  final bool inShell;
  final void Function(AdminConsoleSection section, {int subTab}) onNavigate;

  static AdminChromeScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<AdminChromeScope>();
  }

  @override
  bool updateShouldNotify(AdminChromeScope oldWidget) =>
      inShell != oldWidget.inShell;
}

/// Adaptive Enterprise Admin Shell modeled after Niventa's `PlatformShell`.
class AdminManagementShell extends StatelessWidget {
  const AdminManagementShell({
    required this.activeSection,
    required this.onNavigate,
    required this.body,
    super.key,
    this.badges,
    this.health,
  });

  static const double _tabletBreakpoint = 900;
  static const double _desktopBreakpoint = 1180;

  final AdminConsoleSection activeSection;
  final void Function(AdminConsoleSection section, {int subTab}) onNavigate;
  final Widget body;
  final AdminBadges? badges;
  final AdminSystemHealth? health;

  List<AdminNavDestination> _destinations() {
    return <AdminNavDestination>[
      const AdminNavDestination(
        section: AdminConsoleSection.overview,
        label: 'مرکز فرماندهی',
        icon: LucideIcons.layoutDashboard,
        group: AdminNavGroup.command,
      ),
      AdminNavDestination(
        section: AdminConsoleSection.approvals,
        label: 'تأیید و ممیزی محتوا',
        icon: LucideIcons.shieldCheck,
        group: AdminNavGroup.command,
        badgeCount: badges?.approvals ?? 0,
        badgeTone: TrainerTone.warning,
      ),
      const AdminNavDestination(
        section: AdminConsoleSection.users,
        label: 'کاربران و روابط',
        icon: LucideIcons.users,
        group: AdminNavGroup.people,
      ),
      const AdminNavDestination(
        section: AdminConsoleSection.chats,
        label: 'ایمنی گفتگوها',
        icon: LucideIcons.messageSquareWarning,
        group: AdminNavGroup.people,
      ),
      AdminNavDestination(
        section: AdminConsoleSection.finops,
        label: 'عملیات مالی FinOps',
        icon: LucideIcons.landmark,
        group: AdminNavGroup.finance,
        badgeCount: badges?.finops ?? 0,
        badgeTone: TrainerTone.danger,
      ),
      const AdminNavDestination(
        section: AdminConsoleSection.pricing,
        label: 'تعرفه و تخفیف',
        icon: LucideIcons.tags,
        group: AdminNavGroup.finance,
      ),
      const AdminNavDestination(
        section: AdminConsoleSection.comms,
        label: 'ارتباطات و اخبار',
        icon: LucideIcons.megaphone,
        group: AdminNavGroup.platform,
      ),
      const AdminNavDestination(
        section: AdminConsoleSection.audit,
        label: 'گزارش ممیزی (Audit)',
        icon: LucideIcons.scrollText,
        group: AdminNavGroup.platform,
      ),
      AdminNavDestination(
        section: AdminConsoleSection.system,
        label: 'سلامت و سیستم',
        icon: LucideIcons.cpu,
        group: AdminNavGroup.platform,
        badgeCount: badges?.system ?? 0,
        badgeTone: TrainerTone.danger,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final destinations = _destinations();
    final current = destinations.firstWhere(
      (d) => d.section == activeSection,
      orElse: () => destinations.first,
    );
    final width = MediaQuery.sizeOf(context).width;
    final totalBadge = badges?.total ?? 0;

    final scopedBody = AdminChromeScope(
      inShell: true,
      onNavigate: onNavigate,
      child: body,
    );

    if (width >= _tabletBreakpoint) {
      final collapsed = width < _desktopBreakpoint;
      return Scaffold(
        backgroundColor: p.bg,
        body: Row(
          textDirection: TextDirection.rtl,
          children: [
            _AdminSidebar(
              destinations: destinations,
              activeSection: activeSection,
              onSelect: (s) => onNavigate(s),
              collapsed: collapsed,
              health: health,
            ),
            Expanded(
              child: Column(
                children: [
                  _AdminDesktopTopBar(
                    current: current,
                    totalBadge: totalBadge,
                    health: health,
                    onGoOverview: activeSection == AdminConsoleSection.overview
                        ? null
                        : () => onNavigate(AdminConsoleSection.overview),
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1280),
                        child: scopedBody,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        systemOverlayStyle: context.systemOverlayStyle,
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        leadingWidth: 56,
        leading: Builder(
          builder: (ctx) => Center(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => Scaffold.of(ctx).openDrawer(),
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: p.border),
                      ),
                      child: SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          LucideIcons.menu,
                          size: 19,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    if (totalBadge > 0)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: p.tone(TrainerTone.danger).fg,
                            shape: BoxShape.circle,
                            border: Border.all(color: p.surface, width: 1.5),
                          ),
                          child: const SizedBox(width: 10, height: 10),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        title: Row(
          children: [
            Icon(current.icon, size: 17, color: p.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                current.label,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (activeSection != AdminConsoleSection.overview)
            IconButton(
              tooltip: 'مرکز فرماندهی',
              onPressed: () => onNavigate(AdminConsoleSection.overview),
              icon: Icon(
                LucideIcons.layoutDashboard,
                size: 19,
                color: p.textSecondary,
              ),
            ),
          IconButton(
            tooltip: 'گزارش ممیزی',
            onPressed: () => onNavigate(AdminConsoleSection.audit),
            icon: Icon(
              LucideIcons.scrollText,
              size: 19,
              color: p.accent,
            ),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(46),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(height: 1, thickness: 1, color: p.borderSubtle),
              _MobileQuickNavStrip(
                destinations: destinations,
                activeSection: activeSection,
                onSelect: (s) => onNavigate(s),
              ),
              Divider(height: 1, thickness: 1, color: p.border),
            ],
          ),
        ),
      ),
      drawer: _AdminDrawer(
        destinations: destinations,
        activeSection: activeSection,
        health: health,
        onSelect: (s) {
          Navigator.of(context).pop();
          onNavigate(s);
        },
      ),
      body: scopedBody,
    );
  }
}

class _MobileQuickNavStrip extends StatelessWidget {
  const _MobileQuickNavStrip({
    required this.destinations,
    required this.activeSection,
    required this.onSelect,
  });

  final List<AdminNavDestination> destinations;
  final AdminConsoleSection activeSection;
  final ValueChanged<AdminConsoleSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: destinations.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final dest = destinations[index];
          final selected = dest.section == activeSection;
          return Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => onSelect(dest.section),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: selected ? p.accentSoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? p.accentBorder : Colors.transparent,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      dest.icon,
                      size: 14,
                      color: selected ? p.accent : p.textSecondary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      dest.label,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected ? p.accent : p.textSecondary,
                      ),
                    ),
                    if (dest.badgeCount > 0) ...[
                      const SizedBox(width: 5),
                      TrainerStatusPill(
                        label: TrainerConsoleFormat.count(dest.badgeCount),
                        tone: dest.badgeTone,
                        compact: true,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _AdminDesktopTopBar extends StatelessWidget {
  const _AdminDesktopTopBar({
    required this.current,
    required this.totalBadge,
    this.health,
    this.onGoOverview,
  });

  final AdminNavDestination current;
  final int totalBadge;
  final AdminSystemHealth? health;
  final VoidCallback? onGoOverview;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.chrome,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: SizedBox(
        height: 58,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Icon(current.icon, size: 18, color: p.accent),
              const SizedBox(width: 10),
              Text(
                current.label,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              if (health != null) ...[
                TrainerStatusPill(
                  label: health!.databaseOk
                      ? 'DB ${TrainerConsoleFormat.count(health!.databaseLatencyMs)}ms'
                      : 'خطای دیتابیس',
                  tone: health!.databaseOk
                      ? TrainerTone.success
                      : TrainerTone.danger,
                  icon: LucideIcons.database,
                  compact: true,
                ),
                const SizedBox(width: 8),
              ],
              if (totalBadge > 0) ...[
                TrainerStatusPill(
                  label: '${TrainerConsoleFormat.count(totalBadge)} صف باز',
                  tone: TrainerTone.warning,
                  icon: LucideIcons.bellRing,
                ),
                const SizedBox(width: 8),
              ],
              if (onGoOverview != null)
                OutlinedButton.icon(
                  onPressed: onGoOverview,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(LucideIcons.layoutDashboard, size: 15),
                  label: const Text(
                    'فرماندهی',
                    style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.destinations,
    required this.activeSection,
    required this.onSelect,
    required this.collapsed,
    this.health,
  });

  final List<AdminNavDestination> destinations;
  final AdminConsoleSection activeSection;
  final ValueChanged<AdminConsoleSection> onSelect;
  final bool collapsed;
  final AdminSystemHealth? health;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.chrome,
        border: Border(left: BorderSide(color: p.border)),
      ),
      child: SizedBox(
        width: collapsed ? 76 : 264,
        child: Column(
          children: [
            _AdminIdentityHeader(collapsed: collapsed, health: health),
            Divider(height: 1, color: p.borderSubtle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                children: _buildGroupedItems(
                  context: context,
                  destinations: destinations,
                  activeSection: activeSection,
                  onSelect: onSelect,
                  collapsed: collapsed,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminDrawer extends StatelessWidget {
  const _AdminDrawer({
    required this.destinations,
    required this.activeSection,
    required this.onSelect,
    this.health,
  });

  final List<AdminNavDestination> destinations;
  final AdminConsoleSection activeSection;
  final ValueChanged<AdminConsoleSection> onSelect;
  final AdminSystemHealth? health;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Drawer(
      backgroundColor: p.chrome,
      width: 288,
      child: SafeArea(
        child: Column(
          children: [
            _AdminIdentityHeader(collapsed: false, health: health),
            Divider(height: 1, color: p.borderSubtle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                children: _buildGroupedItems(
                  context: context,
                  destinations: destinations,
                  activeSection: activeSection,
                  onSelect: onSelect,
                  collapsed: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminIdentityHeader extends StatelessWidget {
  const _AdminIdentityHeader({required this.collapsed, this.health});

  final bool collapsed;
  final AdminSystemHealth? health;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.accentSoft,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.accentBorder),
          ),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(LucideIcons.shield, size: 20, color: p.accent),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.accentBorder),
            ),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Icon(LucideIcons.shield, size: 20, color: p.accent),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'کنسول مدیریت جیم‌آی',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  health?.databaseOk == false
                      ? 'هشدار وضعیت سرویس'
                      : 'پلتفرم عملیاتی و ممیزی',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    color: health?.databaseOk == false
                        ? p.tone(TrainerTone.danger).fg
                        : p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<Widget> _buildGroupedItems({
  required BuildContext context,
  required List<AdminNavDestination> destinations,
  required AdminConsoleSection activeSection,
  required ValueChanged<AdminConsoleSection> onSelect,
  required bool collapsed,
}) {
  final p = TrainerConsolePalette.of(context);
  final widgets = <Widget>[];
  for (final group in AdminNavGroup.values) {
    final items = destinations.where((d) => d.group == group).toList();
    if (items.isEmpty) continue;

    if (!collapsed) {
      widgets.add(
        Padding(
          padding: EdgeInsets.fromLTRB(8, widgets.isEmpty ? 2 : 14, 8, 6),
          child: Text(
            group.label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.textTertiary,
            ),
          ),
        ),
      );
    } else if (widgets.isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(height: 1, color: p.borderSubtle),
        ),
      );
    }

    for (final dest in items) {
      final selected = dest.section == activeSection;
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Tooltip(
            message: collapsed ? dest.label : '',
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(11),
              child: InkWell(
                onTap: () => onSelect(dest.section),
                borderRadius: BorderRadius.circular(11),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: EdgeInsets.symmetric(
                    horizontal: collapsed ? 0 : 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? p.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: selected ? p.accentBorder : Colors.transparent,
                    ),
                  ),
                  child: collapsed
                      ? Center(
                          child: Icon(
                            dest.icon,
                            size: 19,
                            color: selected ? p.accent : p.textSecondary,
                          ),
                        )
                      : Row(
                          children: [
                            Icon(
                              dest.icon,
                              size: 18,
                              color: selected ? p.accent : p.textSecondary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                dest.label,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected ? p.accent : p.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (dest.badgeCount > 0)
                              TrainerStatusPill(
                                label: TrainerConsoleFormat.count(dest.badgeCount),
                                tone: dest.badgeTone,
                                compact: true,
                              ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      );
    }
  }
  return widgets;
}
