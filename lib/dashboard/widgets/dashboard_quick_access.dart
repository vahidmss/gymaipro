import 'package:flutter/material.dart';
import 'package:gymaipro/chat/services/chat_unread_notifier.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/navigation/constants/navigation_constants.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/profile/widgets/weight_widgets.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/weekly_weight_service.dart';
import 'package:gymaipro/trainer_ranking/screens/trainer_ranking_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// میانبرهای باز و لمسی ورزشی — بدون کادر بانکی و خط‌کشی تکراری.
class DashboardQuickAccess extends StatelessWidget {
  const DashboardQuickAccess({super.key});

  Future<void> _logWeight(BuildContext context) async {
    WeightWidgets.showWeightGuidanceDialog(context, (weightStr) async {
      final weight = WeeklyWeightService.parseWeightInput(weightStr);
      if (weight == null) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'وزن واردشده معتبر نیست (مثلاً ۷۵٫۵)',
              style: GymTypography.body,
            ),
          ),
        );
        return;
      }
      final profile = await SimpleProfileService.getCurrentProfile();
      final userId = profile?['id']?.toString();
      if (userId == null || userId.isEmpty) return;
      final result = await WeeklyWeightService.recordWeeklyWeightDetailed(
        userId,
        weight,
      );
      if (!context.mounted) return;
      if (result.success) {
        DashboardCacheService().invalidateDashboard();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'وزن شما با موفقیت ثبت شد',
              style: GymTypography.body,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message ?? 'ثبت وزن انجام نشد. لطفاً دوباره تلاش کنید.',
              style: GymTypography.body,
            ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unread = context.watch<ChatUnreadNotifier>().unreadCount;

    final items = <_QuickItem>[
      _QuickItem(
        icon: LucideIcons.scale,
        label: 'ثبت وزن',
        onTap: () => _logWeight(context),
      ),
      _QuickItem(
        icon: LucideIcons.users,
        label: 'مربیان',
        onTap: () {
          Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const TrainerRankingScreen(),
            ),
          );
        },
      ),
      _QuickItem(
        icon: LucideIcons.school,
        label: 'آکادمی',
        onTap: () => MainNavigationScreen.openAcademy(),
      ),
      if (unread > 0)
        _QuickItem(
          icon: LucideIcons.messageCircle,
          label: 'پیام‌ها',
          badge: unread > 99 ? '+۹۹' : GymNumbers.integer(unread),
          onTap: () => MainNavigationScreen.navigateToSocial(),
        )
      else
        _QuickItem(
          icon: LucideIcons.wallet,
          label: 'کیف پول',
          onTap: () => openMainMyClub(initialTab: MyClubTabs.wallet),
        ),
    ];

    return Column(
      children: [
        Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
              child: Text(
                'دسترسی سریع',
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
            ),
            InkWell(
              onTap: () => MainNavigationScreen.navigateToTab(
                NavigationConstants.moreIndex,
              ),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.rtl,
                  children: [
                    Text(
                      'همه',
                      style: GymTypography.metaStrong.copyWith(
                        color: t.inkAccent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      LucideIcons.chevronLeft,
                      size: 15,
                      color: t.inkAccent,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          textDirection: TextDirection.rtl,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _QuickTile(item: items[i])),
            ],
          ],
        ),
      ],
    );
  }
}

class _QuickItem {
  const _QuickItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final String? badge;
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.item});

  final _QuickItem item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasBadge = item.badge != null;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: hasBadge ? t.accentSoft : t.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: hasBadge ? t.accentBorder : t.borderSubtle,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      item.icon,
                      size: 21,
                      color: t.inkAccent,
                    ),
                  ),
                  if (hasBadge)
                    Positioned(
                      right: -6,
                      top: -5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: t.danger.fg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.bg, width: 1.5),
                        ),
                        child: Text(
                          item.badge!,
                          style: GymTypography.consoleDenseStrong.tabular
                              .copyWith(
                                fontSize: 10.5,
                                height: 1,
                                color: Colors.white,
                              ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                item.label,
                style: GymTypography.metaStrong.copyWith(
                  fontSize: 12.5,
                  color: t.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
