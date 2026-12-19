import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:gymaipro/admin/screens/admin_dashboard_screen.dart';
import 'package:gymaipro/navigation/constants/navigation_constants.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/navigation/utils/app_role.dart';
import 'package:gymaipro/profile/widgets/weight_widgets.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/weekly_weight_service.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Role-aware quick-action bottom sheet for the center (+) trigger.
Future<void> showPlusActionSheet(BuildContext context, {String? userRole}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => _PlusActionSheet(userRole: userRole),
  );
}

class _PlusActionSheet extends StatelessWidget {
  const _PlusActionSheet({this.userRole});

  final String? userRole;

  bool get _isTrainer => AppRole.isTrainer(userRole);
  bool get _isAdmin => AppRole.isAdmin(userRole);

  Future<void> _closeThen(
    BuildContext sheetContext,
    FutureOr<void> Function(BuildContext navContext) action,
  ) async {
    final navContext = Navigator.of(sheetContext, rootNavigator: true).context;
    final delay = GymMotion.durationOf(sheetContext, GymMotion.interactive);
    Navigator.of(sheetContext).pop();
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (!navContext.mounted) return;
    await action(navContext);
  }

  Future<void> _logWeight(BuildContext navContext) async {
    WeightWidgets.showWeightGuidanceDialog(navContext, (weightStr) async {
      final weight = WeeklyWeightService.parseWeightInput(weightStr);
      if (weight == null) {
        if (!navContext.mounted) return;
        ScaffoldMessenger.of(navContext).showSnackBar(
          const SnackBar(
            content: Text(
              'وزن واردشده معتبر نیست (مثلاً ۷۵.۵)',
              style: GymTypography.meta,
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
      if (!navContext.mounted) return;
      if (result.success) {
        DashboardCacheService().invalidateDashboard();
        MainNavigationScreen.notifyDashboardForeground();
        ScaffoldMessenger.of(navContext).showSnackBar(
          const SnackBar(
            content: Text(
              'وزن با موفقیت ثبت شد',
              style: GymTypography.meta,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(navContext).showSnackBar(
          SnackBar(
            content: Text(
              result.message ?? 'ثبت وزن انجام نشد. دوباره تلاش کنید.',
              style: GymTypography.meta,
            ),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final actions = _isAdmin
        ? <_PlusAction>[
            _PlusAction(
              icon: LucideIcons.shield,
              title: 'داشبورد فرماندهی ادمین',
              hint: 'مدیریت کاربران، مالی و محتوا',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  if (!MainNavigationScreen.navigateToAdminDashboard()) {
                    Navigator.pushNamed(nav, '/admin-dashboard');
                  }
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.arrowUpCircle,
              title: 'درخواست‌های برداشت',
              hint: 'بررسی و تایید تسویه مربیان',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  if (!MainNavigationScreen.navigateToAdminDashboard(
                    initialIndex: AdminDashboardScreen.payoutRequestsIndex,
                  )) {
                    Navigator.pushNamed(nav, '/admin-payout-requests');
                  }
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.slidersHorizontal,
              title: 'کنترل دسترسی و حالت نگهداری',
              hint: 'بروزرسانی اجباری و فلگ‌های سیستم',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  if (!MainNavigationScreen.navigateToAdminDashboard(
                    initialIndex: AdminDashboardScreen.accessControlIndex,
                  )) {
                    Navigator.pushNamed(nav, '/admin-dashboard');
                  }
                }),
              ),
            ),
          ]
        : _isTrainer
        ? <_PlusAction>[
            _PlusAction(
              icon: LucideIcons.dumbbell,
              title: 'ساخت برنامه',
              hint: 'طراحی برنامه تمرینی جدید',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  Navigator.pushNamed(
                    nav,
                    NavigationConstants.workoutProgramBuilderRoute,
                  );
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.utensils,
              title: 'ساخت برنامه غذایی',
              hint: 'تنظیم رژیم و وعده‌های شاگرد',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  Navigator.pushNamed(
                    nav,
                    NavigationConstants.mealPlanBuilderRoute,
                  );
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.users,
              title: 'مدیریت شاگردان',
              hint: 'مشاهده و پیگیری لیست شاگردان',
              onTap: () => unawaited(
                _closeThen(context, (_) {
                  openMainTrainerDashboard(initialTab: TrainerDeskTabs.students);
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.clipboardCheck,
              title: 'بررسی چک‌این‌ها',
              hint: 'پاسخ به گزارش هفتگی شاگردان',
              onTap: () => unawaited(
                _closeThen(context, (_) {
                  openMainTrainerDashboard(initialTab: TrainerDeskTabs.checkIns);
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.inbox,
              title: 'کارتابل سفارش‌ها و درخواست‌ها',
              hint: 'مدیریت سفارش‌های برنامه و درخواست‌های جدید',
              onTap: () => unawaited(
                _closeThen(context, (_) {
                  openMainTrainerDashboard(initialTab: TrainerDeskTabs.requests);
                }),
              ),
            ),
          ]
        : <_PlusAction>[
            _PlusAction(
              icon: LucideIcons.clipboardCheck,
              title: 'ثبت تمرین',
              hint: 'ثبت ست‌ها و تمرین امروز',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  Navigator.pushNamed(nav, NavigationConstants.workoutLogRoute);
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.utensils,
              title: 'ثبت وعده',
              hint: 'ثبت کالری و وعده غذایی',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  Navigator.pushNamed(nav, NavigationConstants.mealLogRoute);
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.clipboardList,
              title: 'درخواست برنامه',
              hint: 'دریافت برنامه تمرینی یا غذایی',
              onTap: () => unawaited(
                _closeThen(context, (nav) {
                  unawaited(WorkoutProgramRequestNavigation.open(nav));
                }),
              ),
            ),
            _PlusAction(
              icon: LucideIcons.scale,
              title: 'ثبت وزن',
              hint: 'به‌روزرسانی وزن هفتگی بدن',
              onTap: () => unawaited(_closeThen(context, _logWeight)),
            ),
          ];

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: t.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(GymRadius.lg),
          ),
          side: BorderSide(color: t.borderSubtle),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.border,
                    borderRadius: GymRadius.pill,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    GymSpacing.lg,
                    14,
                    GymSpacing.lg,
                    12,
                  ),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Expanded(
                        child: Text(
                          'افزودن سریع',
                          style: GymTypography.heading.copyWith(
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: 'بستن',
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          LucideIcons.x,
                          size: 20,
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, thickness: 1, color: t.borderSubtle),
                for (var i = 0; i < actions.length; i++) ...[
                  _PlusActionRow(action: actions[i]),
                  if (i < actions.length - 1)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: t.borderSubtle,
                      indent: 68,
                      endIndent: GymSpacing.lg,
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlusActionRow extends StatelessWidget {
  const _PlusActionRow({required this.action});

  final _PlusAction action;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return InkWell(
      onTap: action.onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GymSpacing.lg,
            vertical: 12,
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.neutralFill,
                  borderRadius: GymRadius.radiusSm,
                  border: Border.all(color: t.borderSubtle),
                ),
                alignment: Alignment.center,
                child: Icon(
                  action.icon,
                  size: 20,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      action.title,
                      style: GymTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (action.hint != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        action.hint!,
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                        maxLines: 1,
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
                color: t.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlusAction {
  const _PlusAction({
    required this.icon,
    required this.title,
    required this.onTap,
    this.hint,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final VoidCallback onTap;
}
