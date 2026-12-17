import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Scope indicating whether the current module is rendered inside
/// [TrainerManagementShell] so nested screens skip duplicate AppBars.
class TrainerChromeScope extends InheritedWidget {
  const TrainerChromeScope({
    required this.inShell,
    required this.onSelectSection,
    required super.child,
    super.key,
  });

  final bool inShell;
  final ValueChanged<TrainerConsoleSection> onSelectSection;

  static TrainerChromeScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<TrainerChromeScope>();
  }

  static bool isInsideShell(BuildContext context) => maybeOf(context)?.inShell ?? false;

  @override
  bool updateShouldNotify(TrainerChromeScope oldWidget) =>
      inShell != oldWidget.inShell;
}

enum TrainerNavGroup {
  operations('نظارت و عملیات'),
  coaching('شاگردان و مربیگری'),
  business('کسب‌وکار و درآمد'),
  brand('برند و ارتباطات');

  const TrainerNavGroup(this.label);
  final String label;
}

class TrainerNavDestination {
  const TrainerNavDestination({
    required this.section,
    required this.label,
    required this.icon,
    required this.group,
    this.badgeCount = 0,
    this.badgeTone = TrainerTone.danger,
  });

  final TrainerConsoleSection section;
  final String label;
  final IconData icon;
  final TrainerNavGroup group;
  final int badgeCount;
  final TrainerTone badgeTone;
}

/// Adaptive Management Shell modeled directly after Niventa's `ManagementShell`:
/// - Mobile (`< 900`): quiet chrome TopBar + grouped RTL Drawer + live badges
/// - Tablet (`900..1180`): collapsed RTL rail sidebar
/// - Desktop/Web (`>= 1180`): full grouped RTL sidebar + top bar + constrained body
class TrainerManagementShell extends StatelessWidget {
  const TrainerManagementShell({
    required this.activeSection,
    required this.onSelectSection,
    required this.body,
    super.key,
    this.trainer,
    this.kpis,
    this.onPreviewPublicProfile,
  });

  static const double _tabletBreakpoint = 900;
  static const double _desktopBreakpoint = 1180;

  final TrainerConsoleSection activeSection;
  final ValueChanged<TrainerConsoleSection> onSelectSection;
  final Widget body;
  final TrainerIdentityBrief? trainer;
  final TrainerKpis? kpis;
  final VoidCallback? onPreviewPublicProfile;

  List<TrainerNavDestination> _destinations() {
    final ordersBadge =
        (kpis?.pendingProgramOrders ?? 0) + (kpis?.pendingClientRequests ?? 0);
    final checkInsBadge = kpis?.pendingCheckIns ?? 0;
    final attentionBadge = kpis?.atRiskInactiveClients ?? 0;

    return <TrainerNavDestination>[
      const TrainerNavDestination(
        section: TrainerConsoleSection.overview,
        label: 'داشبورد مربی',
        icon: LucideIcons.layoutDashboard,
        group: TrainerNavGroup.operations,
      ),
      TrainerNavDestination(
        section: TrainerConsoleSection.requests,
        label: 'کارتابل سفارش‌ها',
        icon: LucideIcons.inbox,
        group: TrainerNavGroup.operations,
        badgeCount: ordersBadge,
        badgeTone: (kpis?.delayedOrders ?? 0) > 0
            ? TrainerTone.danger
            : TrainerTone.warning,
      ),
      TrainerNavDestination(
        section: TrainerConsoleSection.checkIns,
        label: 'صف چک‌این‌ها',
        icon: LucideIcons.clipboardCheck,
        group: TrainerNavGroup.operations,
        badgeCount: checkInsBadge,
        badgeTone: TrainerTone.info,
      ),
      TrainerNavDestination(
        section: TrainerConsoleSection.students,
        label: 'مدیریت شاگردان',
        icon: LucideIcons.users,
        group: TrainerNavGroup.coaching,
        badgeCount: attentionBadge,
        badgeTone: TrainerTone.warning,
      ),
      const TrainerNavDestination(
        section: TrainerConsoleSection.content,
        label: 'قالب‌ها و محتوا',
        icon: LucideIcons.library,
        group: TrainerNavGroup.coaching,
      ),
      const TrainerNavDestination(
        section: TrainerConsoleSection.services,
        label: 'خدمات و تعرفه‌ها',
        icon: LucideIcons.tags,
        group: TrainerNavGroup.business,
      ),
      const TrainerNavDestination(
        section: TrainerConsoleSection.finance,
        label: 'مالی و تسویه',
        icon: LucideIcons.wallet,
        group: TrainerNavGroup.business,
      ),
      const TrainerNavDestination(
        section: TrainerConsoleSection.channel,
        label: 'کانال مربی',
        icon: LucideIcons.radio,
        group: TrainerNavGroup.brand,
      ),
      const TrainerNavDestination(
        section: TrainerConsoleSection.profile,
        label: 'پروفایل و نظرات',
        icon: LucideIcons.award,
        group: TrainerNavGroup.brand,
      ),
    ];
  }

  TrainerNavDestination _currentDest(List<TrainerNavDestination> list) {
    return list.firstWhere(
      (d) => d.section == activeSection,
      orElse: () => list.first,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final destinations = _destinations();
    final current = _currentDest(destinations);
    final width = MediaQuery.sizeOf(context).width;
    final totalBadge = kpis?.totalActionNeeded ?? 0;

    final scopedBody = TrainerChromeScope(
      inShell: true,
      onSelectSection: onSelectSection,
      child: body,
    );

    if (width >= _tabletBreakpoint) {
      final collapsed = width < _desktopBreakpoint;
      return Scaffold(
        backgroundColor: p.bg,
        body: Row(
          textDirection: TextDirection.rtl,
          children: [
            _TrainerSidebar(
              destinations: destinations,
              activeSection: activeSection,
              onSelectSection: onSelectSection,
              trainer: trainer,
              collapsed: collapsed,
              onPreviewPublicProfile: onPreviewPublicProfile,
            ),
            Expanded(
              child: Column(
                children: [
                  _DesktopTopBar(
                    current: current,
                    trainer: trainer,
                    totalBadge: totalBadge,
                    onGoOverview: activeSection == TrainerConsoleSection.overview
                        ? null
                        : () => onSelectSection(TrainerConsoleSection.overview),
                    onPreviewPublicProfile: onPreviewPublicProfile,
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1240),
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
            child: Tooltip(
              message: 'منوی مدیریت مربی',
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
          if (activeSection != TrainerConsoleSection.overview)
            IconButton(
              tooltip: 'بازگشت به داشبورد مربی',
              onPressed: () => onSelectSection(TrainerConsoleSection.overview),
              icon: Icon(
                LucideIcons.layoutDashboard,
                size: 19,
                color: p.textSecondary,
              ),
            ),
          if (onPreviewPublicProfile != null)
            IconButton(
              tooltip: 'پیش‌نمایش صفحه عمومی من',
              onPressed: onPreviewPublicProfile,
              icon: Icon(
                LucideIcons.externalLink,
                size: 19,
                color: p.accent,
              ),
            ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(42),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Divider(height: 1, thickness: 1, color: p.borderSubtle),
              _MobileQuickNavStrip(
                destinations: destinations,
                activeSection: activeSection,
                onSelectSection: onSelectSection,
              ),
              Divider(height: 1, thickness: 1, color: p.border),
            ],
          ),
        ),
      ),
      drawer: _TrainerDrawer(
        destinations: destinations,
        activeSection: activeSection,
        onSelectSection: (s) {
          Navigator.of(context).pop();
          onSelectSection(s);
        },
        trainer: trainer,
      ),
      body: scopedBody,
    );
  }
}

class _MobileQuickNavStrip extends StatefulWidget {
  const _MobileQuickNavStrip({
    required this.destinations,
    required this.activeSection,
    required this.onSelectSection,
  });

  final List<TrainerNavDestination> destinations;
  final TrainerConsoleSection activeSection;
  final ValueChanged<TrainerConsoleSection> onSelectSection;

  @override
  State<_MobileQuickNavStrip> createState() => _MobileQuickNavStripState();
}

class _MobileQuickNavStripState extends State<_MobileQuickNavStrip> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void didUpdateWidget(covariant _MobileQuickNavStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeSection != widget.activeSection) {
      _scrollToActive();
    }
  }

  void _scrollToActive() {
    if (!_scrollCtrl.hasClients) return;
    final idx = widget.destinations.indexWhere(
      (d) => d.section == widget.activeSection,
    );
    if (idx < 0) return;
    final maxScroll = _scrollCtrl.position.maxScrollExtent;
    final target = (idx * 96.0 - 48.0).clamp(0.0, maxScroll);
    _scrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return SizedBox(
      height: 40,
      child: ListView.separated(
        controller: _scrollCtrl,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        itemCount: widget.destinations.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final dest = widget.destinations[index];
          final selected = dest.section == widget.activeSection;
          return Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              onTap: () => widget.onSelectSection(dest.section),
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 9),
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
                      size: 13.5,
                      color: selected ? p.accent : p.textSecondary,
                    ),
                    const SizedBox(width: 5),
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
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.tone(dest.badgeTone).bg,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: p.tone(dest.badgeTone).border),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          child: Text(
                            TrainerConsoleFormat.count(dest.badgeCount),
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: p.tone(dest.badgeTone).fg,
                            ),
                          ),
                        ),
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

class _DesktopTopBar extends StatelessWidget {
  const _DesktopTopBar({
    required this.current,
    required this.totalBadge,
    this.trainer,
    this.onGoOverview,
    this.onPreviewPublicProfile,
  });

  final TrainerNavDestination current;
  final TrainerIdentityBrief? trainer;
  final int totalBadge;
  final VoidCallback? onGoOverview;
  final VoidCallback? onPreviewPublicProfile;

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
              Flexible(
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
              const Spacer(),
              if (totalBadge > 0) ...[
                TrainerStatusPill(
                  label: '${TrainerConsoleFormat.count(totalBadge)} اقدام فوری',
                  tone: TrainerTone.warning,
                  icon: LucideIcons.bellRing,
                ),
                const SizedBox(width: 10),
              ],
              if (onGoOverview != null) ...[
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
                    'داشبورد',
                    style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (onPreviewPublicProfile != null)
                FilledButton.icon(
                  onPressed: onPreviewPublicProfile,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accentSoft,
                    foregroundColor: p.accent,
                    elevation: 0,
                    side: BorderSide(color: p.accentBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(LucideIcons.externalLink, size: 14),
                  label: const Text(
                    'ویترین عمومی من',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrainerSidebar extends StatelessWidget {
  const _TrainerSidebar({
    required this.destinations,
    required this.activeSection,
    required this.onSelectSection,
    required this.collapsed,
    this.trainer,
    this.onPreviewPublicProfile,
  });

  final List<TrainerNavDestination> destinations;
  final TrainerConsoleSection activeSection;
  final ValueChanged<TrainerConsoleSection> onSelectSection;
  final bool collapsed;
  final TrainerIdentityBrief? trainer;
  final VoidCallback? onPreviewPublicProfile;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.chrome,
        border: Border(left: BorderSide(color: p.border)),
      ),
      child: SizedBox(
        width: collapsed ? 76 : 256,
        child: Column(
          children: [
            _BrandIdentityHeader(trainer: trainer, collapsed: collapsed),
            Divider(height: 1, color: p.borderSubtle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                children: _buildGroupedNavItems(
                  context: context,
                  destinations: destinations,
                  activeSection: activeSection,
                  onSelectSection: onSelectSection,
                  collapsed: collapsed,
                ),
              ),
            ),
            if (!collapsed && onPreviewPublicProfile != null) ...[
              Divider(height: 1, color: p.borderSubtle),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: onPreviewPublicProfile,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: p.accent,
                      side: BorderSide(color: p.accentBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    icon: const Icon(LucideIcons.eye, size: 15),
                    label: const Text(
                      'مشاهده پروفایل عمومی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrainerDrawer extends StatelessWidget {
  const _TrainerDrawer({
    required this.destinations,
    required this.activeSection,
    required this.onSelectSection,
    this.trainer,
  });

  final List<TrainerNavDestination> destinations;
  final TrainerConsoleSection activeSection;
  final ValueChanged<TrainerConsoleSection> onSelectSection;
  final TrainerIdentityBrief? trainer;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Drawer(
      backgroundColor: p.chrome,
      width: 286,
      child: SafeArea(
        child: Column(
          children: [
            _BrandIdentityHeader(trainer: trainer, collapsed: false),
            Divider(height: 1, color: p.borderSubtle),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                children: _buildGroupedNavItems(
                  context: context,
                  destinations: destinations,
                  activeSection: activeSection,
                  onSelectSection: onSelectSection,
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

class _BrandIdentityHeader extends StatelessWidget {
  const _BrandIdentityHeader({required this.collapsed, this.trainer});

  final TrainerIdentityBrief? trainer;
  final bool collapsed;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final name = trainer?.displayName ?? 'میز کار مربی';
    if (collapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: TrainerAvatar(
          name: name,
          imageUrl: trainer?.avatarUrl,
          size: 40,
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Row(
        children: [
          TrainerAvatar(
            name: name,
            imageUrl: trainer?.avatarUrl,
            size: 44,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (trainer?.isVerified == true) ...[
                      const SizedBox(width: 4),
                      Icon(LucideIcons.badgeCheck, size: 15, color: p.accent),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'پنل حرفه‌ای مربیگری جیم‌آی',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    color: p.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

List<Widget> _buildGroupedNavItems({
  required BuildContext context,
  required List<TrainerNavDestination> destinations,
  required TrainerConsoleSection activeSection,
  required ValueChanged<TrainerConsoleSection> onSelectSection,
  required bool collapsed,
}) {
  final p = TrainerConsolePalette.of(context);
  final widgets = <Widget>[];

  for (final group in TrainerNavGroup.values) {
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
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: p.textTertiary,
            ),
          ),
        ),
      );
    } else if (widgets.isNotEmpty) {
      widgets.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Divider(height: 1, color: p.borderSubtle),
      ));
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
                onTap: () => onSelectSection(dest.section),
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
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Icon(
                                dest.icon,
                                size: 19,
                                color: selected ? p.accent : p.textSecondary,
                              ),
                              if (dest.badgeCount > 0)
                                Positioned(
                                  top: -4,
                                  right: -6,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: p.tone(dest.badgeTone).fg,
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(
                                        color: p.chrome,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      child: Text(
                                        dest.badgeCount > 9
                                            ? '+۹'
                                            : TrainerConsoleFormat.count(
                                                dest.badgeCount,
                                              ),
                                        style: const TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                          height: 1.1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
