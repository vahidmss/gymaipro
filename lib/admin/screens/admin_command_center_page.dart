import 'package:flutter/material.dart';
import 'package:gymaipro/admin/console/admin_management_shell.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Executive Admin Command Center modeled after Niventa's `PlatformDashboardPage`
/// & `ManagementDashboardPage`.
class AdminCommandCenterPage extends StatelessWidget {
  const AdminCommandCenterPage({
    required this.onNavigate,
    required this.onRefresh,
    super.key,
    this.summary,
    this.loading = false,
    this.errorMessage,
  });

  final AdminCommandSummary? summary;
  final bool loading;
  final String? errorMessage;
  final Future<void> Function() onRefresh;
  final void Function(AdminConsoleSection section, {int subTab}) onNavigate;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    if (loading && summary == null) {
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

    if (errorMessage != null && summary == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(horizontal),
          child: TrainerErrorPanel(message: errorMessage!, onRetry: onRefresh),
        ),
      );
    }

    final data = summary;
    if (data == null) return const SizedBox.shrink();
    final k = data.kpis;
    final h = data.systemHealth;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(horizontal, 14, horizontal, 32),
        children: [
          TrainerModuleHero(
            title: 'مرکز فرماندهی پلتفرم جیم‌آی',
            subtitle:
                '${TrainerConsoleFormat.todayJalaliFull()} · پایش زنده کاربران، عملیات مالی، صف‌های تأیید و سلامت سرویس',
            icon: LucideIcons.shield,
            badgeLabel: h.databaseOk
                ? 'سالم · ${TrainerConsoleFormat.count(h.databaseLatencyMs)}ms'
                : 'هشدار DB',
            badgeTone: h.databaseOk ? TrainerTone.success : TrainerTone.danger,
            onRefresh: onRefresh,
            primaryAction: TrainerHeroAction(
              label: 'گزارش ممیزی',
              icon: LucideIcons.scrollText,
              onPressed: () => onNavigate(AdminConsoleSection.audit),
            ),
          ),
          const SizedBox(height: 18),

          const TrainerSectionHeader(
            title: 'شاخص‌های کلیدی پلتفرم',
            subtitle: 'برای ورود مستقیم به هر بخش روی کارت مربوطه ضربه بزنید',
            icon: LucideIcons.activity,
          ),
          const SizedBox(height: 12),
          TrainerResponsiveGrid(
            minItemWidth: 260,
            mobileColumns: 2,
            children: [
              TrainerMetricCard(
                label: 'کل کاربران',
                value: TrainerConsoleFormat.count(k.totalUsers),
                icon: LucideIcons.users,
                tone: TrainerTone.brand,
                badge: '+${TrainerConsoleFormat.count(k.newUsers7d)} هفته',
                caption:
                    '${TrainerConsoleFormat.count(k.trainersCount)} مربی · ${TrainerConsoleFormat.count(k.bannedUsersCount)} مسدود',
                onTap: () => onNavigate(AdminConsoleSection.users),
              ),
              TrainerMetricCard(
                label: 'برداشت‌های در انتظار',
                value: TrainerConsoleFormat.count(k.pendingPayoutsCount),
                icon: LucideIcons.arrowUpCircle,
                tone: k.pendingPayoutsCount > 0
                    ? TrainerTone.danger
                    : TrainerTone.success,
                badge: k.pendingPayoutsCount > 0 ? 'اقدام مالی' : 'تسویه‌شده',
                emphasized: k.pendingPayoutsCount > 0,
                caption: TrainerConsoleFormat.tomanFromRial(k.pendingPayoutsRial),
                onTap: () => onNavigate(AdminConsoleSection.finops, subTab: 1),
              ),
              TrainerMetricCard(
                label: 'صف تأیید محتوا',
                value: TrainerConsoleFormat.count(k.totalPendingApprovals),
                icon: LucideIcons.shieldCheck,
                tone: k.totalPendingApprovals > 0
                    ? TrainerTone.warning
                    : TrainerTone.success,
                badge: k.totalPendingApprovals > 0 ? 'نیازمند بررسی' : 'پاک',
                emphasized: k.totalPendingApprovals > 0,
                caption:
                    '${TrainerConsoleFormat.count(k.pendingCertificatesCount)} مدرک · ${TrainerConsoleFormat.count(k.pendingCustomExercisesCount)} حرکت',
                onTap: () => onNavigate(AdminConsoleSection.approvals),
              ),
              TrainerMetricCard(
                label: 'درآمد این ماه',
                value: TrainerConsoleFormat.tomanFromRial(
                  k.monthlyRevenueRial,
                  withUnit: false,
                ),
                icon: LucideIcons.trendingUp,
                tone: TrainerTone.success,
                caption:
                    'تومان · کل: ${TrainerConsoleFormat.tomanFromRial(k.totalRevenueRial)}',
                onTap: () => onNavigate(AdminConsoleSection.finops),
              ),
              TrainerMetricCard(
                label: 'امانی مسدود',
                value: TrainerConsoleFormat.count(k.frozenEscrowsCount),
                icon: LucideIcons.lock,
                tone: k.frozenEscrowsCount > 0
                    ? TrainerTone.danger
                    : TrainerTone.info,
                caption:
                    '${TrainerConsoleFormat.count(k.activeSubscriptionsCount)} اشتراک فعال AI',
                onTap: () => onNavigate(AdminConsoleSection.finops, subTab: 2),
              ),
              TrainerMetricCard(
                label: 'کرش‌های ۲۴ ساعت',
                value: TrainerConsoleFormat.count(k.crashes24hCount),
                icon: LucideIcons.bug,
                tone: k.crashes24hCount > 0
                    ? TrainerTone.danger
                    : TrainerTone.success,
                caption:
                    'مجموع کرش باز: ${TrainerConsoleFormat.count(k.openCrashesTotal)}',
                onTap: () => onNavigate(AdminConsoleSection.system, subTab: 2),
              ),
            ],
          ),
          const SizedBox(height: 22),

          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 900;
              final queue = _UrgentQueueSection(
                items: data.urgentQueue,
                onNavigate: onNavigate,
              );
              final quick = _AdminQuickActions(onNavigate: onNavigate);
              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: queue),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: quick),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  queue,
                  const SizedBox(height: 20),
                  quick,
                ],
              );
            },
          ),
          const SizedBox(height: 22),

          _RecentAuditSection(
            audits: data.recentAudits,
            onViewAll: () => onNavigate(AdminConsoleSection.audit),
          ),
        ],
      ),
    );
  }
}

class _UrgentQueueSection extends StatelessWidget {
  const _UrgentQueueSection({
    required this.items,
    required this.onNavigate,
  });

  final List<AdminUrgentItem> items;
  final void Function(AdminConsoleSection section, {int subTab}) onNavigate;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TrainerSectionHeader(
          title: 'صف اقدامات فوری ادمین',
          subtitle: 'برداشت‌ها، مدارک، حرکات اختصاصی و امانی‌های مسدود',
          icon: LucideIcons.zap,
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const TrainerEmptyPanel(
            icon: LucideIcons.checkCheck,
            title: 'هیچ اقدام فوری باز نیست',
            subtitle: 'همه صف‌های برداشت، تأیید مدارک و حرکات مربیان پاک است.',
          )
        else
          TrainerPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.borderSubtle),
                  _UrgentRow(item: items[i], onNavigate: onNavigate),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _UrgentRow extends StatelessWidget {
  const _UrgentRow({required this.item, required this.onNavigate});

  final AdminUrgentItem item;
  final void Function(AdminConsoleSection section, {int subTab}) onNavigate;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final (IconData icon, TrainerTone tone, String tag) = switch (item.type) {
      'pending_payout' => (
          LucideIcons.arrowUpCircle,
          TrainerTone.danger,
          'برداشت'
        ),
      'pending_certificate' => (
          LucideIcons.award,
          TrainerTone.warning,
          'مدرک مربی'
        ),
      'pending_custom_exercise' => (
          LucideIcons.dumbbell,
          TrainerTone.info,
          'حرکت اختصاصی'
        ),
      'frozen_escrow' => (LucideIcons.lock, TrainerTone.danger, 'امانی مسدود'),
      _ => (LucideIcons.bell, TrainerTone.neutral, 'اقدام'),
    };
    final colors = p.tone(tone);

    return InkWell(
      onTap: () {
        switch (item.type) {
          case 'pending_payout':
            onNavigate(AdminConsoleSection.finops, subTab: 1);
          case 'frozen_escrow':
            onNavigate(AdminConsoleSection.finops, subTab: 2);
          case 'pending_certificate':
            onNavigate(AdminConsoleSection.approvals);
          case 'pending_custom_exercise':
            onNavigate(AdminConsoleSection.approvals, subTab: 1);
          default:
            onNavigate(AdminConsoleSection.overview);
        }
      },
      child: Padding(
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
                width: 36,
                height: 36,
                child: Icon(icon, size: 17, color: colors.fg),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.subtitle,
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
            TrainerStatusPill(label: tag, tone: tone, compact: true),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronLeft, size: 16, color: p.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _AdminQuickActions extends StatelessWidget {
  const _AdminQuickActions({required this.onNavigate});

  final void Function(AdminConsoleSection section, {int subTab}) onNavigate;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const TrainerSectionHeader(
          title: 'میانبرهای عملیاتی',
          subtitle: 'دسترسی مستقیم به پرتکرارترین ابزارهای مدیریت',
          icon: LucideIcons.sparkles,
        ),
        const SizedBox(height: 10),
        TrainerQuickActionTile(
          title: 'تأیید برداشت‌های مربیان',
          subtitle: 'بررسی شماره کارت، جریمه و تسویه بانکی',
          icon: LucideIcons.landmark,
          tone: TrainerTone.danger,
          onTap: () => onNavigate(AdminConsoleSection.finops, subTab: 1),
        ),
        const SizedBox(height: 8),
        TrainerQuickActionTile(
          title: 'تأیید مدارک و حرکات اختصاصی',
          subtitle: 'صف یکپارچه تأیید مربیان و کاتالوگ عمومی',
          icon: LucideIcons.shieldCheck,
          tone: TrainerTone.warning,
          onTap: () => onNavigate(AdminConsoleSection.approvals),
        ),
        const SizedBox(height: 8),
        TrainerQuickActionTile(
          title: 'مدیریت کاربران و پرونده ۳۶۰',
          subtitle: 'تغییر نقش، بن/رفع‌بن، کیف پول و اشتراک‌ها',
          icon: LucideIcons.users,
          tone: TrainerTone.brand,
          onTap: () => onNavigate(AdminConsoleSection.users),
        ),
        const SizedBox(height: 8),
        TrainerQuickActionTile(
          title: 'تعرفه، کمیسیون و کد تخفیف',
          subtitle: 'مدیریت قیمت پلن‌های AI و قوانین کمیسیون',
          icon: LucideIcons.tags,
          tone: TrainerTone.info,
          onTap: () => onNavigate(AdminConsoleSection.pricing),
        ),
        const SizedBox(height: 8),
        TrainerQuickActionTile(
          title: 'ارسال همگانی و اخبار اپ',
          subtitle: 'انتشار ایمن اعلان برای کاربران و مربیان',
          icon: LucideIcons.megaphone,
          tone: TrainerTone.violet,
          onTap: () => onNavigate(AdminConsoleSection.comms),
        ),
      ],
    );
  }
}

class _RecentAuditSection extends StatelessWidget {
  const _RecentAuditSection({
    required this.audits,
    required this.onViewAll,
  });

  final List<AdminAuditEntry> audits;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TrainerSectionHeader(
          title: 'آخرین رویدادهای ممیزی (Audit Trail)',
          subtitle: 'ثبت تغییرناپذیر اقدامات حساس مدیریتی و مالی',
          icon: LucideIcons.scrollText,
          trailing: TextButton(
            onPressed: onViewAll,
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
        if (audits.isEmpty)
          const TrainerEmptyPanel(
            icon: LucideIcons.scrollText,
            title: 'هنوز رویداد ممیزی ثبت نشده است',
            subtitle: 'از این پس هر اقدام حساس ادمین به صورت خودکار ثبت می‌شود.',
          )
        else
          TrainerPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < audits.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.borderSubtle),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        TrainerStatusPill(
                          label: audits[i].module,
                          tone: audits[i].severity == 'critical'
                              ? TrainerTone.danger
                              : (audits[i].severity == 'warning'
                                  ? TrainerTone.warning
                                  : TrainerTone.info),
                          compact: true,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                audits[i].summary,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                '${audits[i].actorName} · ${TrainerConsoleFormat.relativeTime(audits[i].createdAt)}',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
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
