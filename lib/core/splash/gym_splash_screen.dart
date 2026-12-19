import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/core/splash/boot_state.dart';
import 'package:gymaipro/core/splash/gym_splash_backdrop.dart';
import 'package:gymaipro/core/splash/gym_splash_emblem.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Root MaterialApp wrapper used exclusively while application bootstrap runs.
class GymSplashMaterialApp extends StatelessWidget {
  const new({
    required this.phase,
    required this.stage,
    required this.showSlowHint,
    required this.failureReason,
    required this.onRetry,
    this.isRetrying = false,
    super.key,
  });

  final BootPhase phase;
  final BootStage stage;
  final bool showSlowHint;
  final BootFailureReason failureReason;
  final VoidCallback onRetry;
  final bool isRetrying;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GymAI Pro',
      debugShowCheckedModeBanner: false,
      theme: GymTheme.dark,
      darkTheme: GymTheme.dark,
      themeMode: ThemeMode.dark,
      home: GymSplashScreen(
        phase: phase,
        stage: stage,
        showSlowHint: showSlowHint,
        failureReason: failureReason,
        onRetry: onRetry,
        isRetrying: isRetrying,
      ),
    );
  }
}

/// Flagship Iron Obsidian & Championship Gold splash screen for GymAI Pro.
///
/// Honors [GymMotion.reduceMotion], RTL Persian typography (`IRANSans`,
/// `letterSpacing: 0`, weights 400/700, zero text below 13px), responsive
/// desktop/mobile viewports, and zero-jank recovery transitions.
class GymSplashScreen extends StatefulWidget {
  const new({
    required this.phase,
    required this.stage,
    required this.showSlowHint,
    required this.failureReason,
    required this.onRetry,
    this.isRetrying = false,
    this.showStageTexture = true,
    super.key,
  });

  final BootPhase phase;
  final BootStage stage;
  final bool showSlowHint;
  final BootFailureReason failureReason;
  final VoidCallback onRetry;
  final bool isRetrying;
  final bool showStageTexture;

  @override
  State<GymSplashScreen> createState() => _GymSplashScreenState();
}

class _GymSplashScreenState extends State<GymSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _sweepController;
  late final AnimationController _shimmerController;

  late final Animation<double> _backdropFade;
  late final Animation<double> _emblemFade;
  late final Animation<double> _emblemScale;
  late final Animation<double> _wordmarkFade;
  late final Animation<double> _wordmarkSlide;
  late final Animation<double> _taglineFade;
  late final Animation<double> _taglineSlide;
  late final Animation<double> _horizonFade;

  bool _animationsConfigured = false;
  bool _lastReducedMotion = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );

    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );

    _backdropFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0, 0.55, curve: GymMotion.curve),
    );
    _emblemFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0, 0.58, curve: GymMotion.curve),
    );
    _emblemScale = Tween<double>(begin: 0.93, end: 1).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0, 0.62, curve: GymMotion.curve),
      ),
    );
    _wordmarkFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.18, 0.72, curve: GymMotion.curve),
    );
    _wordmarkSlide = Tween<double>(begin: 10, end: 0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.18, 0.72, curve: GymMotion.curve),
      ),
    );
    _taglineFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.32, 0.86, curve: GymMotion.curve),
    );
    _taglineSlide = Tween<double>(begin: 8, end: 0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.32, 0.86, curve: GymMotion.curve),
      ),
    );
    _horizonFade = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.42, 1, curve: GymMotion.curve),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = GymMotion.reduceMotion(context);
    if (_animationsConfigured && _lastReducedMotion == reduceMotion) return;
    _animationsConfigured = true;
    _lastReducedMotion = reduceMotion;
    _syncAnimationState(reduceMotion: reduceMotion);
  }

  @override
  void didUpdateWidget(covariant GymSplashScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.phase != widget.phase) {
      _syncAnimationState(reduceMotion: _lastReducedMotion);
    }
  }

  void _syncAnimationState({required bool reduceMotion}) {
    final isFailed = widget.phase == BootPhase.failed;

    if (reduceMotion) {
      _entranceController.value = 1;
      _sweepController
        ..stop()
        ..value = 0.25;
      _shimmerController
        ..stop()
        ..value = 0.5;
      return;
    }

    if (!_entranceController.isCompleted && !_entranceController.isAnimating) {
      _entranceController.forward();
    }

    if (isFailed) {
      _sweepController.stop();
      _shimmerController.stop();
    } else {
      if (!_sweepController.isAnimating) {
        _sweepController.repeat();
      }
      if (!_shimmerController.isAnimating) {
        _shimmerController.repeat();
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _sweepController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final reduceMotion = GymMotion.reduceMotion(context);
    final isFailed = widget.phase == BootPhase.failed;
    final failureSpec = _FailureCopySpec.from(widget.failureReason, t);

    final mq = MediaQuery.of(context);
    final cappedScaler = mq.textScaler.clamp(
      minScaleFactor: 0.9,
      maxScaleFactor: 1.3,
    );

    final overlayStyle = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: t.bgDeep,
      systemNavigationBarIconBrightness: Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: MediaQuery(
        data: mq.copyWith(textScaler: cappedScaler),
        child: Directionality(
          textDirection: GymTypography.direction,
          child: Scaffold(
            backgroundColor: t.bg,
            body: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedBuilder(
                  animation: _backdropFade,
                  builder: (context, _) {
                    return GymSplashBackdrop(
                      isFailed: isFailed,
                      spotlightIntensity: reduceMotion
                          ? 1
                          : _backdropFade.value,
                      showStageTexture: widget.showStageTexture,
                    );
                  },
                ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxHeight < 640;
                      final emblemSize = isCompact ? 108.0 : 132.0;

                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: IntrinsicHeight(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: GymSpacing.xxl,
                                vertical: GymSpacing.xxl,
                              ),
                              child: Column(
                                children: [
                                  Spacer(flex: isFailed ? 2 : 5),
                                  ReadingColumn(
                                    maxWidth: 420,
                                    child: _buildHeroStage(
                                      t: t,
                                      emblemSize: emblemSize,
                                      isCompact: isCompact,
                                      isFailed: isFailed,
                                      reduceMotion: reduceMotion,
                                      failureSpec: failureSpec,
                                    ),
                                  ),
                                  Spacer(flex: isFailed ? 2 : 6),
                                  ReadingColumn(
                                    maxWidth: 420,
                                    child: _buildBottomZone(
                                      t: t,
                                      isCompact: isCompact,
                                      isFailed: isFailed,
                                      reduceMotion: reduceMotion,
                                      failureSpec: failureSpec,
                                    ),
                                  ),
                                  if (isFailed) const Spacer(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroStage({
    required GymTokens t,
    required double emblemSize,
    required bool isCompact,
    required bool isFailed,
    required bool reduceMotion,
    required _FailureCopySpec failureSpec,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: Listenable.merge([
            _entranceController,
            _sweepController,
            _shimmerController,
          ]),
          builder: (context, _) {
            final opacity = isFailed || reduceMotion ? 1.0 : _emblemFade.value;
            final scale = isFailed || reduceMotion ? 1.0 : _emblemScale.value;

            return Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                child: GymSplashEmblem(
                  size: emblemSize,
                  sweepProgress: _sweepController.value,
                  shimmerProgress: _shimmerController.value,
                  isFailed: isFailed,
                  reduceMotion: reduceMotion,
                  failureIcon: failureSpec.icon,
                  failureColor: failureSpec.tone.fg,
                ),
              ),
            );
          },
        ),
        SizedBox(height: isCompact ? GymSpacing.xl : GymSpacing.xxl),
        AnimatedBuilder(
          animation: _entranceController,
          builder: (context, child) {
            final opacity = isFailed || reduceMotion
                ? 1.0
                : _wordmarkFade.value;
            final dy = isFailed || reduceMotion ? 0.0 : _wordmarkSlide.value;
            return Opacity(
              opacity: opacity,
              child: Transform.translate(offset: Offset(0, dy), child: child),
            );
          },
          child: Semantics(
            header: true,
            label: 'GymAI Pro',
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text.rich(
                TextSpan(
                  style: GymTypography.heroDisplay.copyWith(
                    fontSize: isCompact ? 26 : 30,
                    letterSpacing: -0.4,
                    color: t.textPrimary,
                  ),
                  children: [
                    const TextSpan(text: 'GymAI '),
                    TextSpan(
                      text: 'Pro',
                      style: TextStyle(color: t.inkAccent),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
              ),
            ),
          ),
        ),
        const SizedBox(height: GymSpacing.sm),
        AnimatedBuilder(
          animation: _entranceController,
          builder: (context, child) {
            final opacity = isFailed || reduceMotion ? 1.0 : _taglineFade.value;
            final dy = isFailed || reduceMotion ? 0.0 : _taglineSlide.value;
            return Opacity(
              opacity: opacity,
              child: Transform.translate(offset: Offset(0, dy), child: child),
            );
          },
          child: Text(
            'تمرین، تغذیه و مربی هوشمند',
            textAlign: TextAlign.center,
            maxLines: 2,
            style: GymTypography.body.copyWith(
              color: t.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomZone({
    required GymTokens t,
    required bool isCompact,
    required bool isFailed,
    required bool reduceMotion,
    required _FailureCopySpec failureSpec,
  }) {
    final switchDuration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );

    return Padding(
      padding: EdgeInsets.only(
        top: isCompact ? GymSpacing.xxl : GymSpacing.xxxl,
        bottom: isCompact ? GymSpacing.xs : GymSpacing.sm,
      ),
      child: AnimatedBuilder(
        animation: _horizonFade,
        builder: (context, child) {
          final opacity = isFailed || reduceMotion ? 1.0 : _horizonFade.value;
          return Opacity(opacity: opacity, child: child);
        },
        child: AnimatedSwitcher(
          duration: switchDuration,
          switchInCurve: GymMotion.curve,
          switchOutCurve: GymMotion.curve,
          child: isFailed
              ? _buildFailureRecovery(
                  t: t,
                  spec: failureSpec,
                )
              : _buildLoadingHorizon(
                  t: t,
                  reduceMotion: reduceMotion,
                ),
        ),
      ),
    );
  }

  Widget _buildLoadingHorizon({
    required GymTokens t,
    required bool reduceMotion,
  }) {
    final switchDuration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );

    return Column(
      key: const ValueKey<String>('splash_loading_horizon'),
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _sweepController,
          builder: (context, _) {
            return _CalibrationProgressRail(
              targetProgress: widget.stage.progress,
              sweepPhase: _sweepController.value,
              reduceMotion: reduceMotion,
            );
          },
        ),
        const SizedBox(height: GymSpacing.lg),
        AnimatedSwitcher(
          duration: switchDuration,
          switchInCurve: GymMotion.curve,
          switchOutCurve: GymMotion.curve,
          child: widget.showSlowHint
              ? Column(
                  key: const ValueKey<String>('slow_hint'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'در حال اتصال به سرور...',
                      textAlign: TextAlign.center,
                      style: GymTypography.metaStrong.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: GymSpacing.xs),
                    Text(
                      'در صورت روشن بودن فیلترشکن، آن را خاموش کنید.',
                      textAlign: TextAlign.center,
                      style: GymTypography.meta.copyWith(
                        color: t.textTertiary,
                      ),
                    ),
                  ],
                )
              : Text(
                  '${widget.stage.label}...',
                  key: ValueKey<BootStage>(widget.stage),
                  textAlign: TextAlign.center,
                  style: GymTypography.meta.copyWith(
                    color: t.textTertiary,
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildFailureRecovery({
    required GymTokens t,
    required _FailureCopySpec spec,
  }) {
    return ConstrainedBox(
      key: ValueKey<BootFailureReason>(widget.failureReason),
      constraints: const BoxConstraints(maxWidth: 340),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(
            height: 1,
            color: t.borderSubtle,
          ),
          const SizedBox(height: GymSpacing.xl),
          Text(
            spec.title,
            textAlign: TextAlign.center,
            style: GymTypography.heading.copyWith(
              color: t.textPrimary,
            ),
          ),
          const SizedBox(height: GymSpacing.sm),
          Text(
            spec.subtitle,
            textAlign: TextAlign.center,
            style: GymTypography.body.copyWith(
              color: t.textSecondary,
            ),
          ),
          const SizedBox(height: GymSpacing.xxl),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: widget.isRetrying ? null : widget.onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: t.accentFill,
                foregroundColor: t.onAccent,
                disabledBackgroundColor: t.accentFill.withValues(alpha: 0.45),
                disabledForegroundColor: t.onAccent.withValues(alpha: 0.7),
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(GymRadius.sm)),
                ),
                textStyle: GymTypography.control,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.isRetrying)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: t.onAccent,
                      ),
                    )
                  else
                    const Icon(LucideIcons.refreshCw, size: 18),
                  const SizedBox(width: GymSpacing.sm),
                  Flexible(
                    child: Text(
                      widget.isRetrying ? 'در حال تلاش مجدد...' : 'تلاش مجدد',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Precision forged-iron progress rail with Championship Gold calibration sweep.
class _CalibrationProgressRail extends StatelessWidget {
  const new({
    required this.targetProgress,
    required this.sweepPhase,
    required this.reduceMotion,
  });

  final double targetProgress;
  final double sweepPhase;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final clampedProgress = targetProgress.clamp(0.12, 1.0);

    return Semantics(
      label: 'در حال بارگذاری برنامه',
      value: '${(clampedProgress * 100).round()} درصد',
      child: SizedBox(
        width: 176,
        height: 3,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: clampedProgress),
          duration: GymMotion.durationOf(context, GymMotion.normal),
          curve: GymMotion.curve,
          builder: (context, animatedProgress, _) {
            return CustomPaint(
              painter: _CalibrationRailPainter(
                progress: animatedProgress,
                sweepPhase: sweepPhase,
                reduceMotion: reduceMotion,
                trackColor: t.borderSubtle,
                accentColor: t.accentFill,
                accentHighlight: t.accentStrong,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _CalibrationRailPainter extends CustomPainter {
  const new({
    required this.progress,
    required this.sweepPhase,
    required this.reduceMotion,
    required this.trackColor,
    required this.accentColor,
    required this.accentHighlight,
  });

  final double progress;
  final double sweepPhase;
  final bool reduceMotion;
  final Color trackColor;
  final Color accentColor;
  final Color accentHighlight;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(size.height * 0.5);
    final fullRect = RRect.fromRectAndRadius(Offset.zero & size, radius);

    canvas.drawRRect(fullRect, Paint()..color = trackColor);

    final fillWidth = math.max(size.width * progress, size.height * 2);
    final fillRect = Rect.fromLTWH(0, 0, fillWidth, size.height);
    final fillRRect = RRect.fromRectAndRadius(fillRect, radius);

    final fillPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          accentColor.withValues(alpha: 0.65),
          accentColor,
          accentHighlight,
        ],
        stops: const [0.0, 0.72, 1.0],
      ).createShader(fillRect);
    canvas.drawRRect(fillRRect, fillPaint);

    if (!reduceMotion) {
      canvas
        ..save()
        ..clipRRect(fullRect);
      final bandWidth = size.width * 0.32;
      final travel = size.width + bandWidth;
      final left = (sweepPhase * travel) - bandWidth;
      final sweepRect = Rect.fromLTWH(left, 0, bandWidth, size.height);
      final sweepPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            Colors.transparent,
            const Color(0xFFFFF4D1).withValues(alpha: 0.72),
            Colors.transparent,
          ],
        ).createShader(sweepRect);
      canvas
        ..drawRect(sweepRect, sweepPaint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_CalibrationRailPainter oldDelegate) {
    return (oldDelegate.progress - progress).abs() > 0.002 ||
        (!reduceMotion && (oldDelegate.sweepPhase - sweepPhase).abs() > 0.004) ||
        oldDelegate.reduceMotion != reduceMotion;
  }
}

/// Non-interactive dissolving veil shown briefly as the main app paints its
/// first frame underneath, preventing an abrupt single-frame hard cut on boot.
class GymSplashExitVeil extends StatefulWidget {
  const new({
    required this.onCompleted,
    super.key,
  });

  final VoidCallback onCompleted;

  @override
  State<GymSplashExitVeil> createState() => _GymSplashExitVeilState();
}

class _GymSplashExitVeilState extends State<GymSplashExitVeil> {
  double _opacity = 1;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (GymMotion.reduceMotion(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCompleted();
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _opacity = 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _opacity,
        duration: GymMotion.emphasizedDuration,
        curve: GymMotion.curve,
        onEnd: () {
          if (_opacity == 0 && mounted) {
            widget.onCompleted();
          }
        },
        child: const ColoredBox(color: Color(0xFF08090B)),
      ),
    );
  }
}

class _FailureCopySpec {
  const new({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tone,
  });

  factory from(BootFailureReason reason, GymTokens t) {
    switch (reason) {
      case BootFailureReason.serverUnreachable:
        return _FailureCopySpec(
          title: 'پاسخی از سرور دریافت نشد',
          subtitle:
              'اینترنت وصل است اما ارتباط با سرور برقرار نشد. در صورت فعال بودن فیلترشکن، آن را خاموش کنید.',
          icon: LucideIcons.cloudOff,
          tone: t.warning,
        );
      case BootFailureReason.initError:
        return _FailureCopySpec(
          title: 'راه‌اندازی با خطا مواجه شد',
          subtitle: 'مشکلی هنگام آماده‌سازی برنامه پیش آمد. دوباره تلاش کنید.',
          icon: LucideIcons.triangleAlert,
          tone: t.danger,
        );
      case BootFailureReason.noNetwork:
        return _FailureCopySpec(
          title: 'اتصال اینترنت برقرار نیست',
          subtitle: 'اینترنت دستگاه را روشن کنید و دوباره تلاش کنید.',
          icon: LucideIcons.wifiOff,
          tone: t.warning,
        );
      case BootFailureReason.missingConfig:
        return _FailureCopySpec(
          title: 'تنظیمات محیط اجرا بارگذاری نشد',
          subtitle:
              'فایل .env را بسازید و با --dart-define-from-file=.env اجرا کنید.',
          icon: LucideIcons.settings,
          tone: t.warning,
        );
    }
  }

  final String title;
  final String subtitle;
  final IconData icon;
  final GymTone tone;
}
