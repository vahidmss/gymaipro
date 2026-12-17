import 'package:flutter/material.dart';
import 'package:gymaipro/chat/services/chat_unread_notifier.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/navigation/constants/navigation_constants.dart';
import 'package:gymaipro/navigation/utils/app_role.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// Flat 60px bottom navigation bar: home | my club/desk | (+) | messages | more.
///
/// Full-slot hit targets with flush integrated center action button and unread badge.
class CustomBottomNavigation extends StatelessWidget {
  const CustomBottomNavigation({
    required this.currentIndex,
    required this.onTap,
    required this.onPlusTap,
    this.navKeys,
    this.userRole,
    super.key,
  });

  final int currentIndex;
  final void Function(int) onTap;
  final VoidCallback onPlusTap;
  final Map<int, GlobalKey>? navKeys;
  final String? userRole;

  bool get _isTrainer => AppRole.isTrainer(userRole);
  bool get _isAdmin => AppRole.isAdmin(userRole);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return MediaQuery.withClampedTextScaling(
      minScaleFactor: 1,
      maxScaleFactor: 1.15,
      child: Material(
        color: t.chrome,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: t.chrome,
            border: Border(top: BorderSide(color: t.borderSubtle)),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: NavigationConstants.bottomNavHeight,
              child: Row(
                children: [
                  Expanded(
                    child: _NavSlot(
                      key: navKeys?[NavigationConstants.homeIndex],
                      icon: NavigationConstants.homeIcon,
                      label: NavigationConstants.homeLabel,
                      selected: currentIndex == NavigationConstants.homeIndex,
                      onTap: () => onTap(NavigationConstants.homeIndex),
                    ),
                  ),
                  Expanded(
                    child: _NavSlot(
                      key: navKeys?[NavigationConstants.hubIndex],
                      icon: _isAdmin
                          ? LucideIcons.shield
                          : _isTrainer
                          ? NavigationConstants.deskIcon
                          : NavigationConstants.myClubIcon,
                      label: _isAdmin
                          ? 'پنل ادمین'
                          : _isTrainer
                          ? NavigationConstants.deskLabel
                          : NavigationConstants.myClubLabel,
                      selected: currentIndex == NavigationConstants.hubIndex,
                      onTap: () => onTap(NavigationConstants.hubIndex),
                    ),
                  ),
                  _PlusButton(onTap: onPlusTap),
                  Expanded(
                    child: _NavSlot(
                      key: navKeys?[NavigationConstants.roleTabIndex],
                      icon: NavigationConstants.messagesIcon,
                      label: NavigationConstants.messagesLabel,
                      selected:
                          currentIndex == NavigationConstants.roleTabIndex,
                      onTap: () => onTap(NavigationConstants.roleTabIndex),
                      showUnreadBadge: true,
                    ),
                  ),
                  Expanded(
                    child: _NavSlot(
                      key: navKeys?[NavigationConstants.moreIndex],
                      icon: NavigationConstants.moreIcon,
                      label: NavigationConstants.moreLabel,
                      selected: currentIndex == NavigationConstants.moreIndex,
                      onTap: () => onTap(NavigationConstants.moreIndex),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlusButton extends StatelessWidget {
  const _PlusButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Semantics(
      button: true,
      label: NavigationConstants.plusLabel,
      child: Tooltip(
        message: NavigationConstants.plusLabel,
        child: SizedBox(
          width: 56,
          height: NavigationConstants.bottomNavHeight,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: GymRadius.radiusSm,
              child: Center(
                child: Container(
                  width: NavigationConstants.centralButtonSize,
                  height: NavigationConstants.centralButtonSize,
                  decoration: BoxDecoration(
                    color: t.accent,
                    borderRadius: GymRadius.radiusSm,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    NavigationConstants.plusIcon,
                    size: 20,
                    color: t.onAccent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.showUnreadBadge = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool showUnreadBadge;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = selected ? t.inkAccent : t.textSecondary;
    final duration = GymMotion.durationOf(context, GymMotion.interactive);
    final curve = GymMotion.curveOf(context);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: duration,
                  curve: curve,
                  width: 44,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? t.accentSoft : Colors.transparent,
                    borderRadius: GymRadius.pill,
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        icon,
                        color: color,
                        size: NavigationConstants.navItemIconSize,
                      ),
                      if (showUnreadBadge)
                        const PositionedDirectional(
                          end: -8,
                          top: -5,
                          child: _UnreadBadge(),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: NavigationConstants.navItemSpacing),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: AnimatedDefaultTextStyle(
                    duration: duration,
                    curve: curve,
                    style: TextStyle(
                      fontFamily: GymTypography.fontFamily,
                      fontSize: NavigationConstants.navItemFontSize,
                      fontWeight: selected
                          ? GymWeights.bold
                          : GymWeights.regular,
                      height: 1.2,
                      letterSpacing: 0,
                      color: color,
                    ),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Consumer<ChatUnreadNotifier>(
      builder: (context, notifier, _) {
        final count = notifier.unreadCount;
        if (count <= 0) return const SizedBox.shrink();

        final label = count > 99
            ? '${GymNumbers.integer(99)}+'
            : GymNumbers.integer(count);
        return Container(
          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
          padding: EdgeInsets.symmetric(horizontal: count > 9 ? 5 : 4),
          decoration: BoxDecoration(
            color: t.danger.fg,
            borderRadius: GymRadius.pill,
            border: Border.all(color: t.chrome, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: GymTypography.consoleDenseStrong.tabular.copyWith(
              fontSize: 10.5,
              height: 1,
              color: Colors.white,
            ),
            textAlign: TextAlign.center,
          ),
        );
      },
    );
  }
}
