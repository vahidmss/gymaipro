import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/widgets/app_remote_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, this.jumpToLastPage = false});

  final bool jumpToLastPage;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final PageController _pageController;
  late int _currentPage;

  final List<_WelcomePageData> _pages = const [
    _WelcomePageData(
      title: 'تمرین دقیق، با مربی هوشمند',
      description:
          'برنامه، ست‌ها و استراحت هر جلسه را منظم ثبت کنید و با تحلیل علمی پیشرفت کنید.',
      image: 'images/poster1.jpg',
      alignment: Alignment(0, -0.15),
    ),
    _WelcomePageData(
      title: 'برنامه تمرینی و تغذیه اختصاصی',
      description:
          'مربیان تخصصی و هوش مصنوعی متناسب با بدن و هدف شما برنامه دقیق طراحی می‌کنند.',
      image: 'images/poster2.jpg',
    ),
    _WelcomePageData(
      title: 'پیشرفت واقعی در یک نگاه',
      description:
          'روند وزن، رکوردهای شخصی و توزیع تمرین عضلات را شفاف و بدون شلوغی دنبال کنید.',
      image: 'images/poster3.jpg',
    ),
    _WelcomePageData(
      title: 'همراهی مستقیم با مربیان تأییدشده',
      description:
          'مربی مناسب خود را انتخاب کنید، چک‌این هفتگی بفرستید و بازخورد مستقیم بگیرید.',
      image: 'images/poster5.jpg',
      alignment: Alignment(-0.4, -0.12),
    ),
  ];

  @override
  void initState() {
    super.initState();
    final lastPageIndex = _pages.length - 1;
    if (widget.jumpToLastPage) {
      _currentPage = lastPageIndex;
      _pageController = PageController(initialPage: lastPageIndex);
    } else {
      _currentPage = 0;
      _pageController = PageController();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _precacheAround(_currentPage);
    });
  }

  void _precacheAround(int index) {
    for (final i in {index, index + 1}) {
      if (i < 0 || i >= _pages.length) continue;
      unawaited(precacheImage(AssetImage(_pages[i].image), context));
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = _pages[_currentPage];
    final isLast = _currentPage == _pages.length - 1;
    // Full-bleed dark editorial photography uses Forged Carbon dark tokens for effortless contrast.
    final heroAccent = GymTokens.dark.accent;
    final heroOnAccent = GymTokens.dark.onAccent;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: GymTokens.dark.bg,
          body: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                  _precacheAround(index);
                },
                itemCount: _pages.length,
                itemBuilder: (context, index) {
                  final p = _pages[index];
                  return AppRemoteImage(
                    path: p.image,
                    fit: BoxFit.cover,
                    alignment: p.alignment,
                    errorWidget: ColoredBox(color: GymTokens.dark.bg),
                  );
                },
              ),

              // Controlled top edge + lower-third clearing for crisp WCAG AA legibility.
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x55090B0E),
                        Color(0x00090B0E),
                        Color(0xA6090B0E),
                        Color(0xF5090B0E),
                      ],
                      stops: [0.0, 0.24, 0.62, 1.0],
                    ),
                  ),
                ),
              ),

              // Borderless top header: brand wordmark + immediate Login shortcut.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    child: Row(
                      textDirection: TextDirection.rtl,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Image.asset(
                          'images/logofordarkmode.png',
                          height: 24,
                          fit: BoxFit.contain,
                        ),
                        if (!isLast)
                          TextButton(
                            onPressed: () => Navigator.pushReplacementNamed(
                              context,
                              '/login',
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              minimumSize: const Size(44, 44),
                            ),
                            child: Text(
                              'ورود',
                              style: GymTypography.bodyStrong.copyWith(
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Lower-third editorial headline + 1 primary CTA.
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                    child: ReadingColumn(
                      maxWidth: 460,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            page.title,
                            textAlign: TextAlign.center,
                            style: GymTypography.heroDisplay.copyWith(
                              color: Colors.white,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            page.description,
                            textAlign: TextAlign.center,
                            style: GymTypography.body.copyWith(
                              color: Colors.white.withValues(alpha: 0.86),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 20),
                          _PageDots(
                            controller: _pageController,
                            count: _pages.length,
                            index: _currentPage,
                            activeColor: heroAccent,
                          ),
                          const SizedBox(height: 20),
                          if (isLast) ...[
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed: () {
                                  Navigator.pushReplacementNamed(
                                    context,
                                    '/register',
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: heroAccent,
                                  foregroundColor: heroOnAccent,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  textStyle: GymTypography.control,
                                ),
                                child: const Text('شروع رایگان'),
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 44,
                              child: TextButton(
                                onPressed: () {
                                  Navigator.pushReplacementNamed(
                                    context,
                                    '/login',
                                  );
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                ),
                                child: Text(
                                  'حساب کاربری دارید؟ ورود',
                                  style: GymTypography.metaStrong.copyWith(
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                ),
                              ),
                            ),
                          ] else
                            SizedBox(
                              height: 52,
                              child: FilledButton(
                                onPressed: () {
                                  final dur = GymMotion.durationOf(
                                    context,
                                    GymMotion.emphasizedDuration,
                                  );
                                  if (dur == Duration.zero) {
                                    _pageController.jumpToPage(
                                      _currentPage + 1,
                                    );
                                  } else {
                                    unawaited(
                                      _pageController.nextPage(
                                        duration: dur,
                                        curve: GymMotion.curve,
                                      ),
                                    );
                                  }
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: heroAccent,
                                  foregroundColor: heroOnAccent,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  textStyle: GymTypography.control,
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text('ادامه'),
                                    SizedBox(width: 6),
                                    Icon(LucideIcons.chevronLeft, size: 18),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomePageData {
  const _WelcomePageData({
    required this.title,
    required this.description,
    required this.image,
    this.alignment = Alignment.center,
  });
  final String title;
  final String description;
  final String image;
  final Alignment alignment;
}

class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.controller,
    required this.count,
    required this.index,
    required this.activeColor,
  });

  final PageController controller;
  final int count;
  final int index;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final dur = GymMotion.durationOf(context, GymMotion.interactive);
    return SizedBox(
      height: 10,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final page = controller.hasClients
              ? (controller.page ?? index.toDouble())
              : index.toDouble();
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(count, (i) {
              final active = (page - i).abs() < 0.5;
              return AnimatedContainer(
                duration: dur,
                curve: GymMotion.curveOf(context),
                width: active ? 20 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: active
                      ? activeColor
                      : Colors.white.withValues(alpha: 0.38),
                  borderRadius: BorderRadius.circular(999),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}
