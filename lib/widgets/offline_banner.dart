import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/connectivity_service.dart';

class OfflineBanner extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: ConnectivityService.instance.isConnectedStream,
      initialData: true,
      builder: (context, snapshot) {
        final isConnected = snapshot.data ?? true;
        if (isConnected) return const SizedBox.shrink();

        final t = context.tokens;

        return Material(
          type: MaterialType.transparency,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(
              GymSpacing.md,
              GymSpacing.sm,
              GymSpacing.md,
              0,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: GymSpacing.lg,
              vertical: GymSpacing.md,
            ),
            decoration: BoxDecoration(
              color: t.danger.bg,
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.danger.border),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: t.isDark ? 0.28 : 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.wifi_off_rounded, color: t.danger.fg, size: 20),
                const SizedBox(width: GymSpacing.md),
                Expanded(
                  child: Text(
                    'اتصال اینترنت برقرار نیست. لطفاً اینترنت را روشن کنید.',
                    textAlign: TextAlign.start,
                    style: GymTypography.metaStrong.copyWith(
                      color: t.textPrimary,
                      decoration: TextDecoration.none,
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
