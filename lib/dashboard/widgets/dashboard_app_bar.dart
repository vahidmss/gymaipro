import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/notification/providers/notification_provider.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/widgets/notification_icon.dart';
import 'package:provider/provider.dart';

/// اپ‌بار یکپارچه Home — برند GymAI و نوتیفیکیشن بدون جداکننده خشک.
class DashboardAppBar extends StatelessWidget implements PreferredSizeWidget {
  const DashboardAppBar({super.key});

  static const _logoLight = 'images/logoforlightmode.png';
  static const _logoDark = 'images/logofordarkmode.png';

  @override
  Size get preferredSize => const Size.fromHeight(52);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final logoAsset = t.isDark ? _logoDark : _logoLight;

    return AppBar(
      systemOverlayStyle: context.systemOverlayStyle,
      backgroundColor: t.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      toolbarHeight: 52,
      automaticallyImplyLeading: false,
      titleSpacing: 0,
      title: Padding(
        padding: const EdgeInsetsDirectional.only(start: 16),
        child: Image.asset(
          logoAsset,
          height: 28,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          alignment: AlignmentDirectional.centerStart,
        ),
      ),
      actions: [
        NotificationIcon(
          onTap: () async {
            await Navigator.pushNamed(context, '/notifications');
            if (context.mounted) {
              unawaited(
                context.read<NotificationProvider>().refreshUnreadCount(),
              );
            }
          },
        ),
        const SizedBox(width: 8),
      ],
    );
  }
}
