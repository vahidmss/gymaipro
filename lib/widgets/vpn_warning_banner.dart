import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/connectivity_service.dart';

class VpnWarningBanner extends StatefulWidget {
  const new({super.key});

  @override
  State<VpnWarningBanner> createState() => _VpnWarningBannerState();
}

class _VpnWarningBannerState extends State<VpnWarningBanner> {
  bool _dismissed = false;

  Future<bool> _checkVpnOnce() async {
    final svc = ConnectivityService.instance;
    await svc.checkNow();
    return svc.isVpn;
  }

  late final Future<bool> _vpnFuture = _checkVpnOnce();

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return const SizedBox.shrink();

    // فقط وقتی دستگاه خودش وی‌پی‌ان را گزارش کند بنر نشان بده (بدون اتکا به آی‌پی)
    return FutureBuilder<bool>(
      future: _vpnFuture,
      builder: (context, snapshot) {
        if (_dismissed) return const SizedBox.shrink();
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        if (snapshot.data != true) return const SizedBox.shrink();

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
            padding: const EdgeInsetsDirectional.fromSTEB(
              GymSpacing.md,
              GymSpacing.sm,
              GymSpacing.xs,
              GymSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: t.warning.bg,
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.warning.border),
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
                Icon(Icons.public_rounded, color: t.warning.fg, size: 20),
                const SizedBox(width: GymSpacing.sm),
                Expanded(
                  child: Text(
                    'وی‌پی‌ان روشن است. برای سرعت بیشتر خاموشش کنید.',
                    textAlign: TextAlign.start,
                    style: GymTypography.metaStrong.copyWith(
                      color: t.textPrimary,
                      decoration: TextDecoration.none,
                    ),
                    softWrap: true,
                  ),
                ),
                IconButton(
                  tooltip: 'بستن',
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: t.textSecondary,
                  ),
                  onPressed: () {
                    setState(() {
                      _dismissed = true;
                    });
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
