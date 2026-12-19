import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/core/splash/gym_splash_emblem.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/screens/welcome/welcome_backdrop.dart';
import 'package:gymaipro/screens/welcome/welcome_stage_cards.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Flagship 3-slide onboarding experience for GymAI Pro.
///
/// Pairs the Iron Obsidian & Championship Gold studio stage with live,
/// native Persian product previews across training, nutrition/progress,
/// and verified coaching — maintaining fixed thumb-zone CTA geometry
/// across all slides.
class WelcomeScreen extends StatefulWidget {
  const new({
    super.key,
    this.jumpToLastPage = false,
    this.showStageTexture = true,
  });

  final bool jumpToLastPage;
  final bool showStageTexture;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final PageController _pageController;
  late int _currentPage;

  static const List<_WelcomeSlideSpec> _slides = <_WelcomeSlideSpec>[
    _WelcomeSlideSpec(
      title: 'تمرین دقیق، با مربی هوشمند',
      description:
          'برنامه اختصاصی، ثبت ست‌ها و استراحت هر جلسه را منظم و بدون حواس‌پرتی پیش ببرید.',
    ),
    _WelcomeSlideSpec(
      title: 'تغذیه و پیشرفت در یک نگاه',
      description:
          'کالری و درشت‌مغذی‌های روزانه را بسنجید و رشد رکوردهای خود را شفاف دنبال کنید.',
    ),
    _WelcomeSlideSpec(
      title: 'همراهی با مربیان تأییدشده',
      description:
          'مربی مناسب خود را انتخاب کنید، چک‌این هفتگی بفرستید و بازخورد تخصصی بگیرید.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    final lastIndex = _slides.length - 1;
    _currentPage = widget.jumpToLastPage ? lastIndex : 0;
    _pageController = PageController(initialPage: _currentPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _animateToPage(int index) {
    final target = index.clamp(0, _slides.length - 1);
    final duration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );
    if (duration == Duration.zero) {
      _pageController.jumpToPage(target);
      return;
    }
    _pageController.animateToPage(
      target,
      duration: duration,
      curve: GymMotion.curve,
    );
  }

  void _goToLogin() {
    Navigator.pushReplacementNamed(context, '/login');
  }

  void _goToRegister() {
    Navigator.pushReplacementNamed(context, '/register');
  }

  Widget _buildStageFor(int index, {required bool isCompact}) {
    switch (index) {
      case 0:
        return WelcomeWorkoutStage(isCompact: isCompact);
      case 1:
        return WelcomeNutritionStage(isCompact: isCompact);
      default:
        return WelcomeCoachStage(isCompact: isCompact);
    }
  }

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final isLast = _currentPage == _slides.length - 1;
    final slide = _slides[_currentPage];
    final reduceMotion = GymMotion.reduceMotion(context);
    final switchDuration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );

    final rawScaler = MediaQuery.textScalerOf(context);
    final cappedScaler = rawScaler.clamp(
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
      child: MediaQuery.withClampedTextScaling(
        minScaleFactor: 0.9,
        maxScaleFactor: 1.3,
        child: Directionality(
          textDirection: GymTypography.direction,
          child: Scaffold(
            backgroundColor: t.bg,
            resizeToAvoidBottomInset: false,
            body: Stack(
              fit: StackFit.expand,
              children: [
                WelcomeStudioBackdrop(
                  showStageTexture: widget.showStageTexture,
                ),
                SafeArea(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxHeight < 680;
                      final isWide = constraints.maxWidth >= 760;
                      final stageMaxWidth = isWide ? 480.0 : 420.0;
                      final textScale = cappedScaler.scale(1);
                      final stageHeight =
                          (isCompact ? 296.0 : 326.0) *
                          math.max(1, textScale * 0.96);
                      final fitsWithoutScroll =
                          constraints.maxHeight >= 740 && textScale <= 1.05;

                      final content = Column(
                        mainAxisSize: fitsWithoutScroll
                            ? MainAxisSize.max
                            : MainAxisSize.min,
                        children: [
                          _buildTopBar(t: t, isWide: isWide),
                          if (fitsWithoutScroll)
                            const Spacer(flex: 2)
                          else
                            SizedBox(
                              height: isCompact ? GymSpacing.md : GymSpacing.xl,
                            ),
                          SizedBox(
                            height: stageHeight,
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: _slides.length,
                              onPageChanged: (index) {
                                setState(() => _currentPage = index);
                              },
                              itemBuilder: (context, index) {
                                final stageCard = Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: GymSpacing.xxl,
                                    ),
                                    child: ReadingColumn(
                                      maxWidth: stageMaxWidth,
                                      child: _buildStageFor(
                                        index,
                                        isCompact: isCompact,
                                      ),
                                    ),
                                  ),
                                );

                                if (reduceMotion) return stageCard;

                                // Pure GPU Transform on pre-rasterized child:
                                // zero full-screen setState and zero Opacity saveLayer.
                                return AnimatedBuilder(
                                  animation: _pageController,
                                  child: stageCard,
                                  builder: (context, child) {
                                    final page = _pageController.hasClients
                                        ? (_pageController.page ??
                                              _currentPage.toDouble())
                                        : _currentPage.toDouble();
                                    final delta = (page - index).abs().clamp(
                                      0.0,
                                      1.0,
                                    );
                                    final scale = 1.0 - (delta * 0.045);
                                    final dy = delta * 8;

                                    return Transform.translate(
                                      offset: Offset(0, dy),
                                      child: Transform.scale(
                                        scale: scale,
                                        child: child,
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                          if (fitsWithoutScroll)
                            const Spacer(flex: 2)
                          else
                            SizedBox(
                              height: isCompact ? GymSpacing.md : GymSpacing.xl,
                            ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(
                              GymSpacing.xxl,
                              isCompact ? GymSpacing.md : GymSpacing.lg,
                              GymSpacing.xxl,
                              isCompact ? GymSpacing.lg : GymSpacing.xxl,
                            ),
                            child: ReadingColumn(
                              maxWidth: 440,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  AnimatedSwitcher(
                                    duration: switchDuration,
                                    switchInCurve: GymMotion.curve,
                                    switchOutCurve: GymMotion.curve,
                                    transitionBuilder: (child, animation) {
                                      if (reduceMotion) return child;
                                      final slideOffset = Tween<Offset>(
                                        begin: const Offset(0, 0.08),
                                        end: Offset.zero,
                                      ).animate(animation);
                                      return FadeTransition(
                                        opacity: animation,
                                        child: SlideTransition(
                                          position: slideOffset,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Column(
                                      key: ValueKey<int>(_currentPage),
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          slide.title,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GymTypography.heroDisplay
                                              .copyWith(
                                                fontSize: isCompact ? 24 : 28,
                                                color: t.textPrimary,
                                              ),
                                        ),
                                        const SizedBox(height: GymSpacing.sm),
                                        Text(
                                          slide.description,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GymTypography.body.copyWith(
                                            color: t.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    height: isCompact
                                        ? GymSpacing.lg
                                        : GymSpacing.xl,
                                  ),
                                  _WelcomeProgressBars(
                                    count: _slides.length,
                                    currentIndex: _currentPage,
                                    activeColor: t.accentFill,
                                    inactiveColor: t.border,
                                    onSelect: _animateToPage,
                                  ),
                                  SizedBox(
                                    height: isCompact
                                        ? GymSpacing.lg
                                        : GymSpacing.xl,
                                  ),
                                  SizedBox(
                                    height: 52,
                                    child: FilledButton(
                                      onPressed: isLast
                                          ? _goToRegister
                                          : () =>
                                                _animateToPage(_currentPage + 1),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: t.accentFill,
                                        foregroundColor: t.onAccent,
                                        elevation: 0,
                                        shape: const RoundedRectangleBorder(
                                          borderRadius: BorderRadius.all(
                                            Radius.circular(GymRadius.sm),
                                          ),
                                        ),
                                        textStyle: GymTypography.control,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              isLast ? 'شروع رایگان' : 'ادامه',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: GymSpacing.sm),
                                          const Icon(
                                            LucideIcons.arrowLeft,
                                            size: 18,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: GymSpacing.sm),
                                  // Fixed 44px secondary lane keeps primary
                                  // CTA anchored at identical thumb height.
                                  SizedBox(
                                    height: 44,
                                    child: TextButton(
                                      onPressed: isLast
                                          ? _goToLogin
                                          : () => _animateToPage(
                                              _slides.length - 1,
                                            ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: t.textSecondary,
                                      ),
                                      child: Text(
                                        isLast
                                            ? 'حساب کاربری دارید؟ ورود'
                                            : 'رد کردن',
                                        style: GymTypography.metaStrong
                                            .copyWith(
                                              color: isLast
                                                  ? t.textPrimary.withValues(
                                                      alpha: 0.9,
                                                    )
                                                  : t.textSecondary,
                                            ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );

                      if (fitsWithoutScroll) return content;
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: content,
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

  Widget _buildTopBar({
    required GymTokens t,
    required bool isWide,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? GymSpacing.xxxl : GymSpacing.xl,
        vertical: GymSpacing.md,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const GymBarbellMark(size: 28),
                const SizedBox(width: GymSpacing.sm),
                Flexible(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text.rich(
                      TextSpan(
                        style: GymTypography.brandWordmark.copyWith(
                          fontSize: 18,
                          letterSpacing: -0.3,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: GymSpacing.sm),
          TextButton(
            onPressed: _goToLogin,
            style: TextButton.styleFrom(
              foregroundColor: t.textPrimary,
              minimumSize: const Size(48, 44),
            ),
            child: Text(
              'ورود',
              style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeSlideSpec {
  const new({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

class _WelcomeProgressBars extends StatelessWidget {
  const new({
    required this.count,
    required this.currentIndex,
    required this.activeColor,
    required this.inactiveColor,
    required this.onSelect,
  });

  final int count;
  final int currentIndex;
  final Color activeColor;
  final Color inactiveColor;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final duration = GymMotion.durationOf(context, GymMotion.interactive);
    final curve = GymMotion.curveOf(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(count, (i) {
        final isActive = i == currentIndex;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(i),
          child: Semantics(
            button: true,
            selected: isActive,
            label: 'اسلاید ${i + 1} از $count',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: AnimatedContainer(
                duration: duration,
                curve: curve,
                width: isActive ? 28 : 8,
                height: 5,
                decoration: BoxDecoration(
                  color: isActive ? activeColor : inactiveColor,
                  borderRadius: GymRadius.pill,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
