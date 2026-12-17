import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/core/pwa_platform.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Guides iPhone/iPad Safari users to Add to Home Screen (no auto-prompt on iOS).
class IosPwaInstallBanner extends StatefulWidget {
  const new({super.key});

  @override
  State<IosPwaInstallBanner> createState() => _IosPwaInstallBannerState();
}

class _IosPwaInstallBannerState extends State<IosPwaInstallBanner> {
  static const _dismissedKey = 'ios_pwa_install_banner_dismissed_v1';

  bool _visible = false;
  bool _showGuide = false;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      unawaited(_evaluate());
    }
  }

  Future<void> _evaluate() async {
    if (!PwaPlatform.shouldOfferIosHomeScreenInstall) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_dismissedKey) ?? false) return;
    if (!mounted) return;
    // Delay so it doesn't fight the splash / first paint.
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    if (!PwaPlatform.shouldOfferIosHomeScreenInstall) return;
    setState(() => _visible = true);
  }

  Future<void> _dismiss({required bool permanent}) async {
    if (permanent) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_dismissedKey, true);
    }
    if (mounted) {
      setState(() {
        _visible = false;
        _showGuide = false;
      });
    }
  }

  void _openGuide() {
    setState(() => _showGuide = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || !_visible) return const SizedBox.shrink();

    final bottom = MediaQuery.paddingOf(context).bottom;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              GymSpacing.md,
              0,
              GymSpacing.md,
              GymSpacing.md + bottom * 0.15,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: AnimatedSwitcher(
                duration: GymMotion.durationOf(
                  context,
                  GymMotion.emphasizedDuration,
                ),
                switchInCurve: GymMotion.curveOf(context),
                switchOutCurve: GymMotion.curveOf(context),
                child: _showGuide
                    ? _buildGuideCard(context)
                    : _buildTeaser(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTeaser(BuildContext context) {
    final t = context.tokens;

    return Container(
      key: const ValueKey<String>('pwa-teaser'),
      padding: const EdgeInsets.symmetric(
        horizontal: GymSpacing.md,
        vertical: GymSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surfaceElevated,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.35 : 0.1),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 40,
            height: 40,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: GymRadius.radiusSm,
                border: Border.all(color: t.accentBorder),
              ),
              child: Icon(
                LucideIcons.smartphone,
                color: t.inkAccent,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: GymSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'نصب روی صفحه اصلی آیفون',
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'مثل اپ واقعی، بدون نوار آدرس؛ از Share اضافه کنید',
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _openGuide,
            style: TextButton.styleFrom(
              foregroundColor: t.inkAccent,
              minimumSize: const Size(0, 44),
            ),
            child: Text(
              'آموزش',
              style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
            ),
          ),
          IconButton(
            tooltip: 'بعداً',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: () => unawaited(_dismiss(permanent: false)),
            icon: Icon(LucideIcons.x, size: 18, color: t.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideCard(BuildContext context) {
    final t = context.tokens;
    const steps = <(IconData, String)>[
      (LucideIcons.share, '۱. دکمه Share (مربع با فلش) پایین Safari را بزنید'),
      (LucideIcons.plusSquare, '۲. گزینه «Add to Home Screen» را انتخاب کنید'),
      (LucideIcons.check, '۳. Add را بزنید تا آیکن GYMAI روی صفحه اصلی بیاید'),
    ];

    return Container(
      key: const ValueKey<String>('pwa-guide'),
      padding: const EdgeInsets.fromLTRB(
        GymSpacing.lg,
        GymSpacing.lg,
        GymSpacing.lg,
        GymSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.surfaceElevated,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.35 : 0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(LucideIcons.info, color: t.inkAccent, size: 20),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: Text(
                  'نصب وب‌اپ GYMAI Pro',
                  style: GymTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'بستن راهنما',
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => setState(() => _showGuide = false),
                icon: Icon(
                  LucideIcons.chevronDown,
                  size: 20,
                  color: t.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.sm),
          Text(
            'در آیفون نصب خودکار وجود ندارد. این کار را فقط یک‌بار در Safari انجام دهید:',
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: GymSpacing.md),
          for (final step in steps) ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(step.$1, size: 18, color: t.inkAccent),
                ),
                const SizedBox(width: GymSpacing.md),
                Expanded(
                  child: Text(
                    step.$2,
                    style: GymTypography.meta.copyWith(color: t.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: GymSpacing.sm),
          ],
          const SizedBox(height: GymSpacing.xs),
          Text(
            'نکته: اعلان سیستمی پوش روی وب‌اپ iOS فعلاً فعال نیست؛ اعلان‌های داخل برنامه کار می‌کنند. بعد از نصب، یک‌بار وارد حساب شوید.',
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: GymSpacing.md),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: () => unawaited(_dismiss(permanent: true)),
                style: TextButton.styleFrom(
                  foregroundColor: t.textSecondary,
                  minimumSize: const Size(0, 44),
                ),
                child: Text(
                  'دیگر نشان نده',
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => unawaited(_dismiss(permanent: false)),
                style: TextButton.styleFrom(
                  foregroundColor: t.inkAccent,
                  minimumSize: const Size(0, 44),
                ),
                child: Text(
                  'باشه',
                  style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
