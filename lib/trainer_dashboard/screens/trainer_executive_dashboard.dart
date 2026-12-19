import 'package:flutter/material.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';
import 'package:gymaipro/trainer_dashboard/widgets/trainer_template_editor_sheet.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TrainerExecutiveDashboard extends StatefulWidget {
  const TrainerExecutiveDashboard({
    required this.onNavigateSection,
    required this.onOpenClient360,
    super.key,
    this.summary,
    this.loading = false,
    this.errorMessage,
    this.onRefresh,
    this.onOpenStudentsWithSegment,
  });

  final TrainerDashboardSummary? summary;
  final bool loading;
  final String? errorMessage;
  final Future<void> Function()? onRefresh;
  final ValueChanged<TrainerConsoleSection> onNavigateSection;
  final ValueChanged<String>? onOpenStudentsWithSegment;
  final void Function(String athleteId, String athleteName) onOpenClient360;

  @override
  State<TrainerExecutiveDashboard> createState() =>
      _TrainerExecutiveDashboardState();
}

class _TrainerExecutiveDashboardState extends State<TrainerExecutiveDashboard> {
  final Set<String> _busyIds = <String>{};

  Future<void> _respondClientRequest(
    TrainerTriageItem item, {
    required bool accept,
  }) async {
    if (_busyIds.contains(item.id)) return;
    if (!accept) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text(
              'رد درخواست شاگردی',
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            content: Text(
              'آیا از رد درخواست شاگردی ${item.athlete.displayName} مطمئن هستید؟',
              style: const TextStyle(fontFamily: AppTheme.fontFamily),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('انصراف'),
              ),
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                child: const Text('بله، رد کن'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    SafeSetState.call(this, () => _busyIds.add(item.id));
    try {
      await TrainerConsoleService.instance.respondToClientRequest(
        item.athlete.id,
        accept: accept,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? 'درخواست شاگردی ${item.athlete.displayName} تأیید شد'
                : 'درخواست شاگردی رد شد',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      await widget.onRefresh?.call();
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
      SafeSetState.call(this, () => _busyIds.remove(item.id));
    }
  }

  void _openBuilderForTriage(TrainerTriageItem item) {
    if (item.serviceType == 'consulting') {
      _openChat(item.athlete);
      return;
    }
    if (item.serviceType == 'package') {
      _showPackageOrderActionSheet(item);
      return;
    }
    final isDiet = item.serviceType == 'diet';
    Navigator.of(context)
        .pushNamed(
          isDiet ? '/meal-plan-builder' : '/workout-program-builder',
          arguments: <String, dynamic>{
            if (isDiet) 'planId': null else 'programId': null,
            'targetUserId': item.athlete.id,
            'targetUserName': item.athlete.displayName,
            'subscriptionId': item.id,
          },
        )
        .then((_) => widget.onRefresh?.call());
  }

  void _showPackageOrderActionSheet(TrainerTriageItem item) {
    final p = TrainerConsolePalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تحویل سفارش پکیج ${item.athlete.displayName}',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TrainerQuickActionTile(
                title: 'ساخت برنامه تمرینی',
                subtitle: 'اتصال خودکار به سفارش پکیج شاگرد',
                icon: LucideIcons.dumbbell,
                tone: TrainerTone.brand,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context)
                      .pushNamed(
                        '/workout-program-builder',
                        arguments: <String, dynamic>{
                          'programId': null,
                          'targetUserId': item.athlete.id,
                          'targetUserName': item.athlete.displayName,
                          'subscriptionId': item.id,
                        },
                      )
                      .then((_) => widget.onRefresh?.call());
                },
              ),
              const SizedBox(height: 8),
              TrainerQuickActionTile(
                title: 'ساخت برنامه غذایی',
                subtitle: 'تنظیم رژیم و درشت‌مغذی برای این سفارش',
                icon: LucideIcons.utensils,
                tone: TrainerTone.success,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context)
                      .pushNamed(
                        '/meal-plan-builder',
                        arguments: <String, dynamic>{
                          'planId': null,
                          'targetUserId': item.athlete.id,
                          'targetUserName': item.athlete.displayName,
                          'subscriptionId': item.id,
                        },
                      )
                      .then((_) => widget.onRefresh?.call());
                },
              ),
              const SizedBox(height: 8),
              TrainerQuickActionTile(
                title: 'تخصیص یک‌کلیکی از قالب آماده',
                subtitle: 'انتخاب از بانک قالب‌ها و تحویل مستقیم سفارش',
                icon: LucideIcons.copyCheck,
                tone: TrainerTone.violet,
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await TrainerAssignTemplateSheet.showForClient(
                    context,
                    athleteId: item.athlete.id,
                    athleteName: item.athlete.displayName,
                    subscriptionId: item.id,
                  );
                  if (ok == true && mounted) {
                    await widget.onRefresh?.call();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openChat(TrainerAthleteBrief athlete) {
    Navigator.of(context).pushNamed(
      '/chat',
      arguments: <String, dynamic>{
        'otherUserId': athlete.id,
        'otherUserName': athlete.displayName,
      },
    );
  }

  void _showQuickCreateSheet() {
    final p = TrainerConsolePalette.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'شروع سریع عملیات مربیگری',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TrainerQuickActionTile(
                title: 'ساخت برنامه تمرینی جدید',
                subtitle: 'طراحی جلسات تمرینی و ارسال مستقیم به شاگرد',
                icon: LucideIcons.dumbbell,
                tone: TrainerTone.brand,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context)
                      .pushNamed('/workout-program-builder')
                      .then((_) => widget.onRefresh?.call());
                },
              ),
              const SizedBox(height: 8),
              TrainerQuickActionTile(
                title: 'ساخت برنامه غذایی جدید',
                subtitle: 'تنظیم وعده‌ها، کالری و درشت‌مغذی‌ها',
                icon: LucideIcons.utensils,
                tone: TrainerTone.success,
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context)
                      .pushNamed('/meal-plan-builder')
                      .then((_) => widget.onRefresh?.call());
                },
              ),
              const SizedBox(height: 8),
              TrainerQuickActionTile(
                title: 'تخصیص از بانک قالب‌ها',
                subtitle: 'استفاده از برنامه‌های آماده برای سرعت بیشتر',
                icon: LucideIcons.copyCheck,
                tone: TrainerTone.violet,
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onNavigateSection(TrainerConsoleSection.content);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    if (widget.loading && widget.summary == null) {
      return _buildSkeleton(horizontal);
    }
    if (widget.errorMessage != null && widget.summary == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(horizontal),
          child: TrainerErrorPanel(
            message: widget.errorMessage!,
            onRetry: () => widget.onRefresh?.call(),
          ),
        ),
      );
    }

    final summary = widget.summary;
    if (summary == null) {
      return _buildSkeleton(horizontal);
    }

    final kpis = summary.kpis;
    final activeRatio = kpis.totalClients > 0
        ? kpis.activeClients / kpis.totalClients
        : 0.0;

    return RefreshIndicator(
      onRefresh: () async => widget.onRefresh?.call(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          if (widget.errorMessage != null) ...[
            TrainerErrorPanel(
              message: widget.errorMessage!,
              onRetry: () => widget.onRefresh?.call(),
            ),
            const SizedBox(height: 12),
          ],
          // 1. Executive Workspace Hero (Niventa _ExecutiveHeroHeader pattern)
          TrainerModuleHero(
            title: 'داشبورد مدیریت ${summary.trainer.displayName}',
            subtitle:
                '${TrainerConsoleFormat.todayJalaliFull()} · ${summary.trainer.isVerified ? 'مربی تأییدشده' : 'میز کار مربیگری'}',
            icon: LucideIcons.layoutDashboard,
            badgeLabel: summary.trainer.reviewsCount > 0
                ? 'امتیاز ${TrainerConsoleFormat.toPersianDigits(summary.trainer.score.toStringAsFixed(1))}'
                : null,
            badgeTone: TrainerTone.brand,
            onRefresh: () => widget.onRefresh?.call(),
            primaryAction: TrainerHeroAction(
              label: 'عملیات سریع',
              icon: LucideIcons.plus,
              onPressed: _showQuickCreateSheet,
            ),
          ),
          const SizedBox(height: 16),

          // 2. Onboarding Readiness Strip (when incomplete)
          if (summary.onboarding.score < 100) ...[
            _OnboardingCard(
              info: summary.onboarding,
              onOpenRoute: (route) {
                switch (route) {
                  case 'services':
                    widget.onNavigateSection(TrainerConsoleSection.services);
                  case 'channel':
                    widget.onNavigateSection(TrainerConsoleSection.channel);
                  default:
                    widget.onNavigateSection(TrainerConsoleSection.profile);
                }
              },
            ),
            const SizedBox(height: 18),
          ],

          // 3. Key Metric Indicators Grid
          const TrainerSectionHeader(
            title: 'شاخص‌های کلیدی امروز',
            subtitle: 'وضعیت لحظه‌ای شاگردان، سفارش‌ها و جریان درآمد',
            icon: LucideIcons.activity,
          ),
          const SizedBox(height: 12),
          TrainerResponsiveGrid(
            minItemWidth: 260,
            mobileColumns: 2,
            children: [
              TrainerMetricCard(
                label: 'شاگردان فعال',
                value: TrainerConsoleFormat.count(kpis.activeClients),
                icon: LucideIcons.users,
                tone: TrainerTone.brand,
                caption:
                    'از مجموع ${TrainerConsoleFormat.count(kpis.totalClients)} شاگرد',
                badge: kpis.totalClients > 0
                    ? '٪${TrainerConsoleFormat.count((activeRatio * 100).round())}'
                    : null,
                progress: kpis.totalClients > 0 ? activeRatio : null,
                onTap: () =>
                    widget.onNavigateSection(TrainerConsoleSection.students),
              ),
              TrainerMetricCard(
                label: 'نیازمند اقدام فوری',
                value: TrainerConsoleFormat.count(kpis.totalActionNeeded),
                icon: LucideIcons.inbox,
                tone: kpis.delayedOrders > 0
                    ? TrainerTone.danger
                    : (kpis.totalActionNeeded > 0
                        ? TrainerTone.warning
                        : TrainerTone.success),
                caption: kpis.delayedOrders > 0
                    ? '${TrainerConsoleFormat.count(kpis.delayedOrders)} سفارش با تأخیر'
                    : (kpis.totalActionNeeded > 0
                        ? '${TrainerConsoleFormat.count(kpis.pendingProgramOrders)} سفارش · ${TrainerConsoleFormat.count(kpis.pendingCheckIns)} چک‌این'
                        : 'همه کارها انجام شده است'),
                badge: kpis.totalActionNeeded > 0 ? 'فوری' : 'مرتب',
                emphasized: kpis.totalActionNeeded > 0,
                onTap: () {
                  final onlyCheckIns =
                      kpis.pendingProgramOrders == 0 &&
                      kpis.pendingClientRequests == 0 &&
                      kpis.pendingCheckIns > 0;
                  widget.onNavigateSection(
                    onlyCheckIns
                        ? TrainerConsoleSection.checkIns
                        : TrainerConsoleSection.requests,
                  );
                },
              ),
              TrainerMetricCard(
                label: 'موجودی قابل برداشت',
                value: TrainerConsoleFormat.tomanFromRial(
                  kpis.withdrawableRial,
                  withUnit: false,
                ),
                icon: LucideIcons.wallet,
                tone: TrainerTone.success,
                caption:
                    'تومان · امانت: ${TrainerConsoleFormat.tomanFromRial(kpis.pendingEscrowRial)}',
                onTap: () =>
                    widget.onNavigateSection(TrainerConsoleSection.finance),
              ),
              TrainerMetricCard(
                label: 'درآمد این ماه',
                value: TrainerConsoleFormat.tomanFromRial(
                  kpis.monthlyEarningsRial,
                  withUnit: false,
                ),
                icon: LucideIcons.trendingUp,
                tone: TrainerTone.info,
                caption:
                    'تومان · کل: ${TrainerConsoleFormat.tomanFromRial(kpis.totalEarningsRial)}',
                onTap: () =>
                    widget.onNavigateSection(TrainerConsoleSection.finance),
              ),
              TrainerMetricCard(
                label: 'چک‌این در انتظار',
                value: TrainerConsoleFormat.count(kpis.pendingCheckIns),
                icon: LucideIcons.clipboardCheck,
                tone: kpis.pendingCheckIns > 0
                    ? TrainerTone.violet
                    : TrainerTone.neutral,
                caption: 'بررسی هفتگی وضعیت شاگردان',
                onTap: () =>
                    widget.onNavigateSection(TrainerConsoleSection.checkIns),
              ),
              TrainerMetricCard(
                label: 'شاگرد نیازمند پیگیری',
                value: TrainerConsoleFormat.count(kpis.atRiskInactiveClients),
                icon: LucideIcons.shieldAlert,
                tone: kpis.atRiskInactiveClients > 0
                    ? TrainerTone.warning
                    : TrainerTone.success,
                caption:
                    '${TrainerConsoleFormat.count(kpis.expiringSubscriptionsSoon)} اشتراک در حال انقضا',
                onTap: () {
                  if (widget.onOpenStudentsWithSegment != null) {
                    widget.onOpenStudentsWithSegment!('attention');
                  } else {
                    widget.onNavigateSection(TrainerConsoleSection.students);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 22),

          // 4. Operational Command: Triage Queue + Quick Actions (Niventa split)
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              final triageWidget = _buildTriageSection(summary.triageQueue);
              final quickActionsWidget = _buildQuickActionsSection();
              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: triageWidget),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: quickActionsWidget),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  triageWidget,
                  const SizedBox(height: 20),
                  quickActionsWidget,
                ],
              );
            },
          ),
          const SizedBox(height: 22),

          // 5. Retention Radar (Everfit / Trainerize churn prevention)
          _buildRetentionRadar(summary.retentionRadar),
          const SizedBox(height: 22),

          // 6. Recent Activity Timeline
          _buildRecentActivity(summary.recentActivity),
        ],
      ),
    );
  }

  Widget _buildTriageSection(List<TrainerTriageItem> items) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrainerSectionHeader(
          title: 'کارتابل فوری امروز',
          subtitle: 'سفارش‌های منتظر برنامه، درخواست‌های جدید و چک‌این‌ها',
          icon: LucideIcons.zap,
          trailing: TextButton(
            onPressed: () =>
                widget.onNavigateSection(TrainerConsoleSection.requests),
            child: Text(
              'مشاهده همه',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const TrainerEmptyPanel(
            icon: LucideIcons.checkCheck,
            title: 'کارتابل امروز کاملاً پاک است',
            subtitle:
                'همه برنامه‌ها، درخواست‌های شاگردی و چک‌این‌ها بررسی شده‌اند.',
          )
        else
          Column(
            children: items
                .take(6)
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _TriageItemCard(
                      item: item,
                      busy: _busyIds.contains(item.id),
                      onOpenClient: () => widget.onOpenClient360(
                        item.athlete.id,
                        item.athlete.displayName,
                      ),
                      onOpenBuilder: () => _openBuilderForTriage(item),
                      onAcceptRequest: () =>
                          _respondClientRequest(item, accept: true),
                      onRejectRequest: () =>
                          _respondClientRequest(item, accept: false),
                      onOpenCheckIns: () => widget.onNavigateSection(
                        TrainerConsoleSection.checkIns,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
      ],
    );
  }

  Widget _buildQuickActionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TrainerSectionHeader(
          title: 'دسترسی سریع',
          subtitle: 'میانبر به ابزارهای پرتکرار مربیگری',
          icon: LucideIcons.sparkles,
        ),
        const SizedBox(height: 10),
        Column(
          children: [
            TrainerQuickActionTile(
              title: 'ساخت برنامه تمرینی',
              subtitle: 'باز کردن طراح برنامه تمرینی',
              icon: LucideIcons.dumbbell,
              tone: TrainerTone.brand,
              onTap: () => Navigator.of(context)
                  .pushNamed('/workout-program-builder')
                  .then((_) => widget.onRefresh?.call()),
            ),
            const SizedBox(height: 8),
            TrainerQuickActionTile(
              title: 'ساخت برنامه غذایی',
              subtitle: 'تنظیم رژیم و درشت‌مغذی‌ها',
              icon: LucideIcons.utensils,
              tone: TrainerTone.success,
              onTap: () => Navigator.of(context)
                  .pushNamed('/meal-plan-builder')
                  .then((_) => widget.onRefresh?.call()),
            ),
            const SizedBox(height: 8),
            TrainerQuickActionTile(
              title: 'بانک قالب‌ها و تمرین‌ها',
              subtitle: 'تخصیص یک‌کلیکی قالب به شاگردان',
              icon: LucideIcons.library,
              tone: TrainerTone.violet,
              onTap: () =>
                  widget.onNavigateSection(TrainerConsoleSection.content),
            ),
            const SizedBox(height: 8),
            TrainerQuickActionTile(
              title: 'انتشار در کانال مربی',
              subtitle: 'اطلاع‌رسانی همگانی به شاگردان',
              icon: LucideIcons.radio,
              tone: TrainerTone.info,
              onTap: () =>
                  widget.onNavigateSection(TrainerConsoleSection.channel),
            ),
            const SizedBox(height: 8),
            TrainerQuickActionTile(
              title: 'تعرفه خدمات و پکیج‌ها',
              subtitle: 'مدیریت قیمت‌ها و تخفیف پکیج',
              icon: LucideIcons.tags,
              tone: TrainerTone.warning,
              onTap: () =>
                  widget.onNavigateSection(TrainerConsoleSection.services),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRetentionRadar(List<TrainerRetentionItem> items) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrainerSectionHeader(
          title: 'رادار حفظ و پیگیری شاگردان',
          subtitle: 'اشتراک‌های رو به اتمام یا شاگردان بدون فعالیت اخیر',
          icon: LucideIcons.radar,
          trailing: items.isNotEmpty
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TrainerStatusPill(
                      label: '${TrainerConsoleFormat.count(items.length)} شاگرد',
                      tone: TrainerTone.warning,
                      compact: true,
                    ),
                    if (items.length > 6) ...[
                      const SizedBox(width: 4),
                      TextButton(
                        onPressed: () {
                          if (widget.onOpenStudentsWithSegment != null) {
                            widget.onOpenStudentsWithSegment!('attention');
                          } else {
                            widget.onNavigateSection(
                              TrainerConsoleSection.students,
                            );
                          }
                        },
                        child: Text(
                          'مشاهده همه',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: p.accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                )
              : null,
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const TrainerEmptyPanel(
            icon: LucideIcons.heartHandshake,
            title: 'همه شاگردان روی روال هستند',
            subtitle:
                'در حال حاضر هیچ شاگرد غیرفعال یا اشتراک در آستانه انقضا ندارید.',
          )
        else
          TrainerPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < items.length && i < 6; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.borderSubtle),
                  _RetentionRow(
                    item: items[i],
                    onOpenClient: () => widget.onOpenClient360(
                      items[i].athlete.id,
                      items[i].athlete.displayName,
                    ),
                    onMessage: () => _openChat(items[i].athlete),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRecentActivity(List<TrainerActivityEntry> entries) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TrainerSectionHeader(
          title: 'فعالیت‌های اخیر',
          subtitle: 'آخرین سفارش‌ها، تحویل برنامه‌ها و تراکنش‌های مالی',
          icon: LucideIcons.history,
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          const TrainerEmptyPanel(
            icon: LucideIcons.clock,
            title: 'هنوز فعالیتی ثبت نشده است',
            subtitle: 'به محض ثبت سفارش یا تحویل برنامه، رویدادها اینجا دیده می‌شوند.',
          )
        else
          TrainerPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < entries.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.borderSubtle),
                  _ActivityTimelineRow(entry: entries[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSkeleton(double horizontal) {
    return ListView(
      padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 28),
      children: const [
        TrainerSkeletonBox(height: 76, radius: 18),
        SizedBox(height: 16),
        TrainerResponsiveGrid(
          minItemWidth: 180,
          mobileColumns: 2,
          children: [
            TrainerSkeletonBox(height: 118, radius: 16),
            TrainerSkeletonBox(height: 118, radius: 16),
            TrainerSkeletonBox(height: 118, radius: 16),
            TrainerSkeletonBox(height: 118, radius: 16),
          ],
        ),
        SizedBox(height: 18),
        TrainerSkeletonBox(height: 180, radius: 16),
      ],
    );
  }
}

class _OnboardingCard extends StatelessWidget {
  const _OnboardingCard({required this.info, required this.onOpenRoute});

  final TrainerOnboardingInfo info;
  final ValueChanged<String> onOpenRoute;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return TrainerPanel(
      borderColor: p.accentBorder,
      backgroundColor: Color.alphaBlend(
        p.accentSoft.withValues(alpha: 0.45),
        p.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.listChecks, size: 17, color: p.accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تکمیل پروفایل حرفه‌ای مربی (${TrainerConsoleFormat.count(info.score)}٪)',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              TrainerStatusPill(
                label:
                    '${TrainerConsoleFormat.count(info.completedSteps)} از ${TrainerConsoleFormat.count(info.totalSteps)}',
                tone: TrainerTone.brand,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: (info.score / 100).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: p.borderSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(p.accent),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: info.items.map((item) {
              return ActionChip(
                onPressed: item.done ? null : () => onOpenRoute(item.route),
                avatar: Icon(
                  item.done ? LucideIcons.circleCheck : LucideIcons.circleDashed,
                  size: 14,
                  color: item.done
                      ? p.tone(TrainerTone.success).fg
                      : p.textSecondary,
                ),
                label: Text(
                  item.label,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: item.done ? p.textTertiary : p.textPrimary,
                    decoration: item.done ? TextDecoration.lineThrough : null,
                  ),
                ),
                backgroundColor: p.surface,
                side: BorderSide(
                  color: item.done
                      ? p.tone(TrainerTone.success).border
                      : p.border,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _TriageItemCard extends StatelessWidget {
  const _TriageItemCard({
    required this.item,
    required this.busy,
    required this.onOpenClient,
    required this.onOpenBuilder,
    required this.onAcceptRequest,
    required this.onRejectRequest,
    required this.onOpenCheckIns,
  });

  final TrainerTriageItem item;
  final bool busy;
  final VoidCallback onOpenClient;
  final VoidCallback onOpenBuilder;
  final VoidCallback onAcceptRequest;
  final VoidCallback onRejectRequest;
  final VoidCallback onOpenCheckIns;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final isUrgent = item.type == 'delayed_order';
    final isOrder = item.type == 'delayed_order' || item.type == 'pending_order';
    final isClientReq = item.type == 'client_request';
    final tone = isUrgent
        ? TrainerTone.danger
        : (isOrder
            ? TrainerTone.warning
            : (isClientReq ? TrainerTone.info : TrainerTone.violet));

    final badgeLabel = switch (item.type) {
      'delayed_order' =>
        'تأخیر ${TrainerConsoleFormat.count(item.waitDays)} روزه',
      'pending_order' => TrainerConsoleFormat.serviceLabel(item.serviceType),
      'client_request' => 'درخواست شاگردی',
      'pending_check_in' => 'چک‌این جدید',
      _ => 'اقدام',
    };

    final subtitle = switch (item.type) {
      'delayed_order' || 'pending_order' =>
        '${TrainerConsoleFormat.serviceLabel(item.serviceType)} · ثبت ${TrainerConsoleFormat.relativeTime(item.createdAt)}',
      'client_request' =>
        'متقاضی شروع تمرین با شما · ${TrainerConsoleFormat.relativeTime(item.createdAt)}',
      'pending_check_in' =>
        '${item.weightKg != null ? 'وزن: ${TrainerConsoleFormat.toPersianDigits(item.weightKg!.toStringAsFixed(1))} ک‌گ · ' : ''}${item.adherenceScore != null ? 'پایبندی: ${TrainerConsoleFormat.count(item.adherenceScore!)}٪' : 'در انتظار بازخورد شما'}',
      _ => '',
    };

    return TrainerPanel(
      borderColor: isUrgent ? p.tone(TrainerTone.danger).border : p.border,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InkWell(
                onTap: onOpenClient,
                borderRadius: BorderRadius.circular(99),
                child: TrainerAvatar(
                  name: item.athlete.displayName,
                  imageUrl: item.athlete.avatarUrl,
                  size: 40,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: onOpenClient,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.athlete.displayName,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 11.5,
                          color: p.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TrainerStatusPill(label: badgeLabel, tone: tone, compact: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (isOrder) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenBuilder,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: Icon(
                      item.serviceType == 'consulting'
                          ? LucideIcons.messageSquare
                          : LucideIcons.filePlus2,
                      size: 15,
                    ),
                    label: Text(
                      item.serviceType == 'consulting'
                          ? 'شروع مشاوره در چت'
                          : (item.serviceType == 'package'
                              ? 'تحویل برنامه پکیج'
                              : 'ساخت و ارسال برنامه'),
                      style: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onOpenClient,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.textPrimary,
                    side: BorderSide(color: p.border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'پرونده',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                    ),
                  ),
                ),
              ] else if (isClientReq) ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : onAcceptRequest,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.tone(TrainerTone.success).fg,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.check, size: 15),
                    label: const Text(
                      'تأیید شاگردی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: busy ? null : onRejectRequest,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.tone(TrainerTone.danger).fg,
                    side: BorderSide(color: p.tone(TrainerTone.danger).border),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(LucideIcons.x, size: 14),
                  label: const Text(
                    'رد',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                    ),
                  ),
                ),
              ] else ...[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenCheckIns,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.tone(TrainerTone.violet).bg,
                      foregroundColor: p.tone(TrainerTone.violet).fg,
                      elevation: 0,
                      side: BorderSide(color: p.tone(TrainerTone.violet).border),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.clipboardCheck, size: 15),
                    label: const Text(
                      'بررسی چک‌این و ثبت بازخورد',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _RetentionRow extends StatelessWidget {
  const _RetentionRow({
    required this.item,
    required this.onOpenClient,
    required this.onMessage,
  });

  final TrainerRetentionItem item;
  final VoidCallback onOpenClient;
  final VoidCallback onMessage;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final daysLeft = item.daysLeft;
    final isExpiring = daysLeft != null;
    final isUrgentExpiry = isExpiring && daysLeft <= 7;
    final tag = isExpiring
        ? (daysLeft < 0
            ? 'منقضی‌شده'
            : (daysLeft == 0
                ? 'امروز منقضی می‌شود'
                : 'انقضا تا ${TrainerConsoleFormat.count(daysLeft)} روز'))
        : (item.daysInactive != null
            ? '${TrainerConsoleFormat.count(item.daysInactive!)} روز غیرفعال'
            : 'بدون ثبت تمرین');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          InkWell(
            onTap: onOpenClient,
            borderRadius: BorderRadius.circular(99),
            child: TrainerAvatar(
              name: item.athlete.displayName,
              imageUrl: item.athlete.avatarUrl,
              size: 38,
              ringColor: isUrgentExpiry
                  ? p.tone(TrainerTone.danger).fg
                  : p.tone(TrainerTone.warning).fg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: onOpenClient,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.athlete.displayName,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  TrainerStatusPill(
                    label: tag,
                    tone: isUrgentExpiry
                        ? TrainerTone.danger
                        : TrainerTone.warning,
                    compact: true,
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'پیام پیگیری',
            onPressed: onMessage,
            icon: Icon(LucideIcons.messageCircle, size: 18, color: p.accent),
          ),
          IconButton(
            tooltip: 'پرونده ۳۶۰',
            onPressed: onOpenClient,
            icon: Icon(
              LucideIcons.chevronLeft,
              size: 18,
              color: p.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTimelineRow extends StatelessWidget {
  const _ActivityTimelineRow({required this.entry});

  final TrainerActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final (IconData icon, TrainerTone tone) = switch (entry.kind) {
      'program_delivered' => (LucideIcons.checkCheck, TrainerTone.success),
      'order_received' => (LucideIcons.shoppingBag, TrainerTone.brand),
      'escrow_release' => (LucideIcons.coins, TrainerTone.success),
      'payout_complete' => (LucideIcons.landmark, TrainerTone.info),
      _ => (LucideIcons.activity, TrainerTone.neutral),
    };
    final colors = p.tone(tone);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: SizedBox(
              width: 34,
              height: 34,
              child: Icon(icon, size: 16, color: colors.fg),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (entry.amountRial != null && entry.amountRial != 0)
                Text(
                  TrainerConsoleFormat.tomanFromRial(entry.amountRial!.abs()),
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                    fontFeatures: TrainerConsoleFormat.tabularFigures,
                  ),
                ),
              Text(
                TrainerConsoleFormat.relativeTime(entry.createdAt),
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
