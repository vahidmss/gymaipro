import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/notification/providers/notification_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

class NotificationIcon extends StatefulWidget {
  const new({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  State<NotificationIcon> createState() => _NotificationIconState();
}

class _NotificationIconState extends State<NotificationIcon> {
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<NotificationProvider>()
        ..attachForCurrentUser();
      unawaited(provider.refreshUnreadCount());
    });
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final reduced = GymMotion.reduceMotion(context);

    return Consumer<NotificationProvider>(
      builder: (context, provider, _) {
        final unreadCount = provider.unreadCount;
        final hasUnread = unreadCount > 0;
        final badgeText = unreadCount > 99
            ? '${GymNumbers.integer(99)}+'
            : GymNumbers.integer(unreadCount);

        return Semantics(
          button: true,
          label: hasUnread
              ? 'اعلان‌ها، ${GymNumbers.integer(unreadCount)} خوانده‌نشده'
              : 'اعلان‌ها',
          child: Tooltip(
            message: 'اعلان‌ها',
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: GymRadius.radiusSm,
                onTapDown: reduced ? null : (_) => _setPressed(true),
                onTapCancel: reduced ? null : () => _setPressed(false),
                onTapUp: reduced ? null : (_) => _setPressed(false),
                onTap: () {
                  if (_pressed) _setPressed(false);
                  widget.onTap?.call();
                },
                child: AnimatedScale(
                  scale: !reduced && _pressed ? 0.94 : 1,
                  duration: GymMotion.durationOf(context, GymMotion.fast),
                  curve: GymMotion.curveOf(context),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Icon(
                          hasUnread ? LucideIcons.bellRing : LucideIcons.bell,
                          color: t.textPrimary,
                          size: 22,
                        ),
                        if (hasUnread)
                          PositionedDirectional(
                            top: 4,
                            end: 2,
                            child: Container(
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: t.danger.fg,
                                borderRadius: GymRadius.pill,
                                border: Border.all(
                                  color: t.chrome,
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                badgeText,
                                textAlign: TextAlign.center,
                                style: GymTypography.consoleDenseStrong
                                    .copyWith(
                                      color: Colors.white,
                                      height: 1.1,
                                    ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
