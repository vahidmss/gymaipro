import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/core/app_initializer.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/services/backend_reachability_service.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/route_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class OfflineScreen extends StatefulWidget {
  const OfflineScreen({this.onReconnect, super.key});

  final VoidCallback? onReconnect;

  @override
  State<OfflineScreen> createState() => _OfflineScreenState();
}

class _OfflineScreenState extends State<OfflineScreen> {
  bool _checking = false;
  String? _statusMessage;
  DateTime? _lastBackPressed;
  StreamSubscription<bool>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    _connectivitySub = ConnectivityService.instance.isConnectedStream.listen((
      online,
    ) {
      if (online && !_checking) {
        unawaited(_tryReconnect());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_connectivitySub?.cancel());
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    final t = context.tokens;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GymTypography.meta.copyWith(color: t.textPrimary),
        ),
        duration: const Duration(seconds: 3),
        backgroundColor: t.surfaceElevated,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: t.border),
        ),
      ),
    );
  }

  Future<void> _tryReconnect() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _statusMessage = 'در حال بررسی اتصال...';
    });

    try {
      final online = await ConnectivityService.instance.checkNow();
      if (!online) {
        setState(() => _statusMessage = null);
        _showSnack('اینترنت برقرار نیست. لطفاً اتصال خود را بررسی کنید.');
        return;
      }

      setState(() => _statusMessage = 'در حال اتصال به سرور...');

      final backendReachable =
          await BackendReachabilityService.isBackendReachable();
      if (!backendReachable) {
        setState(() => _statusMessage = null);
        _showSnack('سرور در دسترس نیست. لطفاً چند لحظه بعد دوباره تلاش کنید.');
        return;
      }

      setState(() => _statusMessage = 'در حال آماده‌سازی برنامه...');

      AuthStateService.resumeAutoRefresh();
      await AppInitializer.initialize();

      if (!AppInitializer.isGymBackendReady) {
        setState(() => _statusMessage = null);
        _showSnack('اتصال به سرور برقرار نشد. لطفاً دوباره تلاش کنید.');
        return;
      }

      final route = await RouteService.getInitialRoute();
      if (!mounted) return;

      if (widget.onReconnect != null) {
        widget.onReconnect!();
        return;
      }

      final navigator = rootNavigator ?? Navigator.of(context);
      if (MainNavigationScreen.isShellActive &&
          tryNavigateIntegratedRoute(route)) {
        navigator.popUntil((r) => r.isFirst);
        return;
      }

      unawaited(navigator.pushNamedAndRemoveUntil(route, (r) => false));
    } catch (e, stack) {
      if (kDebugMode) {
        debugPrint('Offline reconnect error: $e');
        debugPrint('$stack');
      }
      if (mounted) {
        setState(() => _statusMessage = null);
        _showSnack('مشکلی در برقراری اتصال پیش آمد. لطفاً دوباره تلاش کنید.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _statusMessage = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPressed == null ||
            now.difference(_lastBackPressed!) > const Duration(seconds: 2)) {
          _lastBackPressed = now;
          if (mounted) {
            _showSnack('برای خروج، دوباره دکمه بازگشت را بزنید.');
          }
          return;
        }
        await SystemNavigator.pop();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: t.bg,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: ReadingColumn(
                  maxWidth: 420,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.neutralFill,
                          border: Border.all(color: t.border),
                        ),
                        child: Icon(
                          LucideIcons.wifiOff,
                          color: t.textPrimary,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'اتصال برقرار نیست',
                        style: GymTypography.heading.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'اتصال اینترنت یا دسترسی به سرور را بررسی کنید و سپس دوباره تلاش کنید.',
                        textAlign: TextAlign.center,
                        style: GymTypography.body.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: t.accent,
                            foregroundColor: t.onAccent,
                            disabledBackgroundColor: t.accent.withValues(
                              alpha: 0.4,
                            ),
                            disabledForegroundColor: t.onAccent.withValues(
                              alpha: 0.65,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          onPressed: _checking ? null : _tryReconnect,
                          child: AnimatedSwitcher(
                            duration: GymMotion.durationOf(
                              context,
                              GymMotion.standardDuration,
                            ),
                            child: _checking
                                ? SizedBox(
                                    key: const ValueKey('loading'),
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: t.onAccent,
                                    ),
                                  )
                                : const Text(
                                    'تلاش مجدد',
                                    key: ValueKey('text'),
                                    style: GymTypography.control,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      AnimatedOpacity(
                        opacity: _statusMessage != null ? 1.0 : 0.0,
                        duration: GymMotion.durationOf(
                          context,
                          GymMotion.standardDuration,
                        ),
                        curve: GymMotion.curveOf(context),
                        child: Text(
                          _statusMessage ?? '',
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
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
      ),
    );
  }
}
