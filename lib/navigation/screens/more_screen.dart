import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/achievements/screens/achievements_screen.dart';
import 'package:gymaipro/admin/screens/admin_dashboard_screen.dart';
import 'package:gymaipro/ai/entitlement/coach_subscription_plan.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/gamification_labels.dart';
import 'package:gymaipro/debug/debug_account_switcher_sheet.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach/presentation/screens/coach_home_screen.dart';
import 'package:gymaipro/features/coach/presentation/widgets/coach_plan_purchase_sheet.dart';
import 'package:gymaipro/features/legal/navigation/legal_routes.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:gymaipro/navigation/constants/navigation_constants.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/navigation/utils/app_role.dart';
import 'package:gymaipro/payment/models/coach_plan_catalog.dart';
import 'package:gymaipro/payment/services/ai_program_access.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';
import 'package:gymaipro/payment/utils/wallet_refresh_notifier.dart';
import 'package:gymaipro/ranking/screens/leaderboard_screen.dart';
import 'package:gymaipro/referral/screens/referral_guide_screen.dart';
import 'package:gymaipro/screens/settings_screen.dart';
import 'package:gymaipro/services/app_state.dart';
import 'package:gymaipro/services/avatar_refresh_notifier.dart';
import 'package:gymaipro/services/logout_cache_clear_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';
import 'package:gymaipro/trainer_ranking/screens/trainer_ranking_screen.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// تب «بیشتر» — صفحهٔ واقعی، گروه‌بندی نقش‌محور، بدون تکرار تنظیمات در لیست.
class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  Map<String, dynamic>? _profile;
  int? _walletBalance;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadHeader());
    AvatarRefreshNotifier.instance.addListener(_onHeaderRefresh);
    WalletRefreshNotifier.listen(_onWalletRefresh);
  }

  @override
  void dispose() {
    AvatarRefreshNotifier.instance.removeListener(_onHeaderRefresh);
    WalletRefreshNotifier.unlisten(_onWalletRefresh);
    super.dispose();
  }

  void _onHeaderRefresh() {
    if (!mounted) return;
    unawaited(_loadHeader());
  }

  void _onWalletRefresh(WalletRefreshSignal _) {
    if (!mounted) return;
    unawaited(_loadHeader());
  }

  Future<void> _loadHeader() async {
    try {
      final results = await Future.wait<dynamic>([
        SimpleProfileService.getCurrentProfile(),
        WalletService().getUserWallet(),
      ]);
      final profile = results[0] as Map<String, dynamic>?;
      final wallet = results[1] as dynamic;
      if (!mounted) return;
      setState(() {
        if (profile != null) _profile = profile;
        _walletBalance =
            (wallet?.availableBalance as int?) ?? (wallet?.balance as int?);
      });
    } catch (_) {}
  }

  String get _role =>
      (_profile?['role'] as String?) ??
      SimpleProfileService.cachedRole ??
      'athlete';
  bool get _isAthlete => AppRole.isAthlete(_role);
  bool get _isTrainer => AppRole.isTrainer(_role);
  bool get _isAdmin => AppRole.isAdmin(_role);

  String get _displayName {
    final first = _profile?['first_name']?.toString() ?? '';
    final last = _profile?['last_name']?.toString() ?? '';
    final combined = '$first $last'.trim();
    if (combined.isNotEmpty) return combined;
    final username = _profile?['username']?.toString();
    if (username != null && username.isNotEmpty) return username;
    return 'کاربر';
  }

  String? get _avatarUrl {
    final url = _profile?['avatar_url']?.toString();
    if (url == null || url.isEmpty) return null;
    return url;
  }

  String get _roleLabel {
    return switch (_role) {
      'trainer' => 'مربی',
      'admin' => 'ادمین',
      _ => 'ورزشکار',
    };
  }

  Future<void> _openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
    );
  }

  Future<void> _openAiProgramPurchase() async {
    final access = await AiProgramAccess().load();
    if (!mounted) return;
    final purchased = await showCoachPlanPurchaseSheet(
      context,
      currentPlan: access.hasPass ? access.plan : CoachSubscriptionPlan.free,
    );
    if ((purchased ?? false) && mounted) {
      // Purchase sheet already opens program builder when appropriate.
    }
  }

  Future<void> _signOut() async {
    if (_signingOut) return;
    setState(() => _signingOut = true);
    try {
      final rootNav = Navigator.of(context, rootNavigator: true);
      final userId = GymBackend.instance.client.auth.currentUser?.id;
      await Future.wait<void>([
        LogoutCacheClearService.clearAllUserData(previousUserId: userId),
        AppState().logout(),
      ]);
      unawaited(rootNav.pushNamedAndRemoveUntil('/welcome', (route) => false));
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('خطا در خروج از حساب کاربری')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        systemOverlayStyle: AppTheme.systemOverlayStyleFor(
          Theme.of(context).brightness,
        ),
        backgroundColor: t.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
        ),
        title: Text(
          NavigationConstants.moreLabel,
          style: GymTypography.heading.copyWith(color: t.textPrimary),
        ),
        actions: [
          IconButton(
            tooltip: 'تنظیمات',
            onPressed: () => unawaited(_openSettings()),
            icon: Icon(
              LucideIcons.settings,
              color: t.textPrimary,
              size: 22,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          GymSpacing.lg,
          GymSpacing.lg,
          GymSpacing.lg,
          GymSpacing.xxxl,
        ),
        children: [
          _ProfileCard(
            name: _displayName,
            roleLabel: _roleLabel,
            avatarUrl: _avatarUrl,
            onTap: () {
              final id = GymBackend.instance.client.auth.currentUser?.id;
              if (id != null && id.isNotEmpty) {
                Navigator.pushNamed(context, '/profile');
              }
            },
          ),
          const SizedBox(height: GymSpacing.xl),
          if (_isAthlete) ...[
            _MoreSectionGroup(
              title: 'مربی و هوش مصنوعی',
              children: [
                _MoreTile(
                  icon: LucideIcons.bot,
                  title: 'مربی AI',
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const CoachHomeScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: GymSpacing.xl),
          ],
          if (_isTrainer) ...[
            _MoreSectionGroup(
              title: 'ابزار مربی',
              children: [
                _MoreTile(
                  icon: LucideIcons.clipboardCheck,
                  title: 'بررسی چک‌این‌ها',
                  onTap: () => MainNavigationScreen.navigateToTrainerDashboard(
                    initialTab: TrainerDeskTabs.checkIns,
                  ),
                ),
                _MoreTile(
                  icon: LucideIcons.inbox,
                  title: 'کارتابل درخواست‌ها و سفارش‌ها',
                  onTap: () => MainNavigationScreen.navigateToTrainerDashboard(
                    initialTab: TrainerDeskTabs.requests,
                  ),
                ),
              ],
            ),
            const SizedBox(height: GymSpacing.xl),
          ],
          if (_isAdmin) ...[
            _MoreSectionGroup(
              title: 'مدیریت سیستم',
              children: [
                _MoreTile(
                  icon: LucideIcons.shield,
                  title: 'داشبورد فرماندهی ادمین',
                  subtitle: 'کاربران، مالی، محتوا و تنظیمات',
                  onTap: () {
                    if (!MainNavigationScreen.navigateToAdminDashboard()) {
                      Navigator.pushNamed(context, '/admin-dashboard');
                    }
                  },
                ),
                _MoreTile(
                  icon: LucideIcons.arrowUpCircle,
                  title: 'درخواست‌های برداشت مربیان',
                  subtitle: 'بررسی و تایید تسویه‌ها',
                  onTap: () {
                    if (!MainNavigationScreen.navigateToAdminDashboard(
                      initialIndex: AdminDashboardScreen.payoutRequestsIndex,
                    )) {
                      Navigator.pushNamed(context, '/admin-payout-requests');
                    }
                  },
                ),
                _MoreTile(
                  icon: LucideIcons.slidersHorizontal,
                  title: 'کنترل دسترسی و حالت نگهداری',
                  subtitle: 'بروزرسانی اجباری، فلگ‌ها و محدودیت دسترسی',
                  onTap: () {
                    if (!MainNavigationScreen.navigateToAdminDashboard(
                      initialIndex: AdminDashboardScreen.accessControlIndex,
                    )) {
                      Navigator.pushNamed(context, '/admin-dashboard');
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: GymSpacing.xl),
          ],
          if (_isAthlete) ...[
            _MoreSectionGroup(
              title: 'پیشرفت',
              children: [
                _MoreTile(
                  icon: GamificationLabels.pointsIcon,
                  title: GamificationLabels.points,
                  onTap: () => MainNavigationScreen.navigateToMyClub(
                    initialTab: MyClubTabs.points,
                  ),
                ),
                _MoreTile(
                  icon: GamificationLabels.achievementsIcon,
                  title: GamificationLabels.achievements,
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const AchievementsScreen(),
                      ),
                    );
                  },
                ),
                _MoreTile(
                  icon: GamificationLabels.rankingIcon,
                  title: GamificationLabels.ranking,
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LeaderboardScreen(),
                      ),
                    );
                  },
                ),
                _MoreTile(
                  icon: LucideIcons.shield,
                  title: 'اطلاعات محرمانه',
                  onTap: () => MainNavigationScreen.navigateToMyClub(
                    initialTab: MyClubTabs.confidential,
                  ),
                ),
              ],
            ),
            const SizedBox(height: GymSpacing.xl),
          ],
          if (!_isAdmin) ...[
            _MoreSectionGroup(
              title: 'تمرین و تغذیه',
              children: [
                if (_isAthlete)
                  _MoreTile(
                    icon: LucideIcons.users,
                    title: 'دوستان',
                    onTap: () => MainNavigationScreen.navigateToMyClub(
                      initialTab: MyClubTabs.friends,
                    ),
                  ),
                _MoreTile(
                  icon: LucideIcons.list,
                  title: 'لیست حرکات',
                  onTap: () => Navigator.pushNamed(
                    context,
                    NavigationConstants.exerciseListRoute,
                  ),
                ),
                _MoreTile(
                  icon: LucideIcons.utensils,
                  title: 'لیست غذاها',
                  onTap: () => Navigator.pushNamed(
                    context,
                    NavigationConstants.foodListRoute,
                  ),
                ),
                if (_isAthlete)
                  _MoreTile(
                    icon: LucideIcons.clipboardList,
                    title: 'درخواست برنامه',
                    onTap: () =>
                        unawaited(WorkoutProgramRequestNavigation.open(context)),
                  ),
              ],
            ),
            const SizedBox(height: GymSpacing.xl),
            _MoreSectionGroup(
              title: 'کشف و اجتماع',
              children: [
                _MoreTile(
                  icon: LucideIcons.trophy,
                  title: 'لیست مربیان',
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const TrainerRankingScreen(),
                      ),
                    );
                  },
                ),
                _MoreTile(
                  icon: LucideIcons.school,
                  title: 'آکادمی',
                  onTap: () => MainNavigationScreen.openAcademy(),
                ),
                _MoreTile(
                  icon: LucideIcons.gift,
                  title: 'دعوت دوستان',
                  onTap: () {
                    Navigator.push<void>(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const ReferralGuideScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: GymSpacing.xl),
            _MoreSectionGroup(
              title: 'مالی و اشتراک',
              children: [
                _MoreTile(
                  icon: LucideIcons.wallet,
                  title: 'کیف پول',
                  subtitle: _walletBalance == null
                      ? null
                      : GymNumbers.tomanFromRial(_walletBalance!),
                  tabularSubtitle: true,
                  onTap: () {
                    if (_isTrainer) {
                      MainNavigationScreen.navigateToTrainerDashboard(
                        initialTab: TrainerDeskTabs.finance,
                      );
                    } else if (!_isAthlete) {
                      Navigator.pushNamed(context, '/wallet');
                    } else {
                      openMainMyClub(initialTab: MyClubTabs.wallet);
                    }
                  },
                ),
              ],
            ),
          ],
          if (_isAthlete) ...[
            const SizedBox(height: GymSpacing.md),
            _PremiumPromoCard(
              onUpgrade: () => unawaited(_openAiProgramPurchase()),
            ),
          ],
          const SizedBox(height: GymSpacing.xl),
          _MoreSectionGroup(
            title: 'پشتیبانی',
            children: [
              _MoreTile(
                icon: LucideIcons.info,
                title: 'درباره جیم‌ای‌آی و پشتیبانی',
                subtitle: 'بازخورد، پیشنهاد و تماس · ۰۹۹۱ ۶۳۹ ۰۷۶۷',
                tabularSubtitle: true,
                onTap: () => Navigator.pushNamed(context, LegalRoutes.about),
              ),
            ],
          ),
          if (kDebugMode) ...[
            const SizedBox(height: GymSpacing.xl),
            _MoreSectionGroup(
              title: 'ابزارهای دیباگ',
              children: [
                _MoreTile(
                  icon: LucideIcons.refreshCw,
                  title: 'ابزارهای دیباگ و سوییچ اکانت',
                  subtitle: 'سوییچ ۱-کلیکی بین کاربران تستی · پرمیوم AI',
                  onTap: () => unawaited(showDebugAccountSwitcherSheet(context)),
                ),
              ],
            ),
          ],
          const SizedBox(height: GymSpacing.xl),
          _MoreSectionGroup(
            children: [
              _MoreTile(
                icon: LucideIcons.logOut,
                title: _signingOut ? 'در حال خروج...' : 'خروج از حساب',
                destructive: true,
                onTap: _signingOut ? null : () => unawaited(_signOut()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MoreSectionGroup extends StatelessWidget {
  const _MoreSectionGroup({
    required this.children,
    this.title,
  });

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, GymSpacing.sm),
            child: Text(
              title!,
              style: GymTypography.metaStrong.copyWith(
                color: t.textSecondary,
              ),
            ),
          ),
        Material(
          color: t.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: GymRadius.radiusMd,
            side: BorderSide(color: t.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: t.borderSubtle,
                    indent: 64,
                    endIndent: GymSpacing.lg,
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.name,
    required this.roleLabel,
    required this.onTap,
    this.avatarUrl,
  });

  final String name;
  final String roleLabel;
  final String? avatarUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Material(
      color: t.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: GymRadius.radiusMd,
        side: BorderSide(color: t.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              ClipOval(
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: avatarUrl != null
                      ? GymaiNetworkImage(imageUrl: avatarUrl!)
                      : ColoredBox(
                          color: t.accentSoft,
                          child: Icon(
                            LucideIcons.user,
                            color: t.inkAccent,
                            size: 24,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: GymTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      roleLabel,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Icon(
                LucideIcons.chevronLeft,
                size: 18,
                color: t.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PremiumPromoCard extends StatelessWidget {
  const _PremiumPromoCard({required this.onUpgrade});

  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final validityText =
        'اعتبار ${GymNumbers.integer(CoachPlanCatalog.defaultValidityDays)} روزه';
    const goldAccent = Color(0xFFF2B738);
    const goldInk = Color(0xFFF5C249);
    const obsidianInk = Color(0xFF0A0906);
    const heroWhite = Color(0xFFF5F4EF);
    const heroMuted = Color(0xFFC9C7BE);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0B0E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: t.isDark ? const Color(0x52F2B738) : const Color(0x66C79221),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.36 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'images/ai_coach_stage_v2.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: Color(0xFF0A0B0E)),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x660A0B0E),
                      Color(0xD90A0B0E),
                      Color(0xF50A0B0E),
                    ],
                    stops: [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(GymSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0x26F2B738),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0x59F2B738)),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.crown,
                        color: goldInk,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: GymSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            CoachPlanCatalog.productTitle,
                            style: GymTypography.heading.copyWith(
                              fontSize: 17,
                              color: heroWhite,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            validityText,
                            style: GymTypography.metaStrong.tabular.copyWith(
                              color: goldInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: GymSpacing.md),
                Text(
                  CoachPlanCatalog.productDescription,
                  style: GymTypography.meta.copyWith(color: heroMuted),
                ),
                const SizedBox(height: GymSpacing.lg),
                FilledButton(
                  onPressed: onUpgrade,
                  style: FilledButton.styleFrom(
                    backgroundColor: goldAccent,
                    foregroundColor: obsidianInk,
                    minimumSize: const Size.fromHeight(46),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  child: Text(
                    'خرید برنامه',
                    style: GymTypography.control.copyWith(color: obsidianInk),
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

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
    this.tabularSubtitle = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool destructive;
  final bool tabularSubtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final primaryColor = destructive ? t.danger.fg : t.textPrimary;
    final secondaryColor = destructive ? t.danger.fg : t.textSecondary;
    final iconWellBg = destructive ? t.danger.bg : t.neutralFill;
    final iconWellBorder = destructive ? t.danger.border : t.borderSubtle;
    final subtitleStyle = tabularSubtitle
        ? GymTypography.meta.tabular.copyWith(color: secondaryColor)
        : GymTypography.meta.copyWith(color: secondaryColor);

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GymSpacing.lg,
            vertical: 10,
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconWellBg,
                  borderRadius: const BorderRadius.all(Radius.circular(10)),
                  border: Border.all(color: iconWellBorder),
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 18,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: GymTypography.bodyStrong.copyWith(
                        color: primaryColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: subtitleStyle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Icon(
                LucideIcons.chevronLeft,
                size: 18,
                color: destructive ? t.danger.fg : t.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
