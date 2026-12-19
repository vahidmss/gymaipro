import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/core/splash/boot_state.dart';
import 'package:gymaipro/core/splash/gym_splash_screen.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

Widget _buildSplashHarness({
  required BootPhase phase,
  BootStage stage = BootStage.connecting,
  bool showSlowHint = false,
  BootFailureReason failureReason = BootFailureReason.noNetwork,
  VoidCallback? onRetry,
  bool isRetrying = false,
  bool disableAnimations = false,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 844),
      disableAnimations: disableAnimations,
      textScaler: textScaler,
    ),
    child: MaterialApp(
      theme: GymTheme.dark,
      home: GymSplashScreen(
        phase: phase,
        stage: stage,
        showSlowHint: showSlowHint,
        failureReason: failureReason,
        isRetrying: isRetrying,
        showStageTexture: false,
        onRetry: onRetry ?? () {},
      ),
    ),
  );
}

void main() {
  group('GymSplashScreen', () {
    testWidgets('renders brand lockup, tagline, and active boot stage', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildSplashHarness(
          phase: BootPhase.loading,
          stage: BootStage.initializingServices,
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.textContaining('GymAI'), findsOneWidget);
      expect(find.textContaining('Pro'), findsOneWidget);
      expect(find.text('تمرین، تغذیه و مربی هوشمند'), findsOneWidget);
      expect(find.text('آماده‌سازی سرویس‌ها...'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('displays calm slow-network and VPN hint without sub-13px text', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildSplashHarness(
          phase: BootPhase.loading,
          showSlowHint: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));

      expect(find.text('در حال اتصال به سرور...'), findsOneWidget);
      expect(
        find.text('در صورت روشن بودن فیلترشکن، آن را خاموش کنید.'),
        findsOneWidget,
      );

      for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
        final size = textWidget.style?.fontSize;
        if (size != null) {
          expect(
            size,
            greaterThanOrEqualTo(13),
            reason: 'Splash screen must not render text smaller than 13px',
          );
        }
      }
    });

    testWidgets('renders each failure reason and invokes retry callback', (
      tester,
    ) async {
      var retryCount = 0;

      final cases = <(BootFailureReason, String, IconData)>[
        (
          BootFailureReason.noNetwork,
          'اتصال اینترنت برقرار نیست',
          LucideIcons.wifiOff,
        ),
        (
          BootFailureReason.serverUnreachable,
          'پاسخی از سرور دریافت نشد',
          LucideIcons.cloudOff,
        ),
        (
          BootFailureReason.initError,
          'راه‌اندازی با خطا مواجه شد',
          LucideIcons.triangleAlert,
        ),
        (
          BootFailureReason.missingConfig,
          'تنظیمات محیط اجرا بارگذاری نشد',
          LucideIcons.settings,
        ),
      ];

      for (final (reason, expectedTitle, expectedIcon) in cases) {
        await tester.pumpWidget(
          _buildSplashHarness(
            phase: BootPhase.failed,
            failureReason: reason,
            onRetry: () => retryCount++,
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text(expectedTitle), findsOneWidget);
        expect(find.byIcon(expectedIcon), findsOneWidget);
      }

      await tester.tap(find.text('تلاش مجدد'));
      await tester.pump();
      expect(retryCount, 1);
    });

    testWidgets('disables retry CTA while retry is in progress', (
      tester,
    ) async {
      var retryCount = 0;
      await tester.pumpWidget(
        _buildSplashHarness(
          phase: BootPhase.failed,
          isRetrying: true,
          onRetry: () => retryCount++,
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('در حال تلاش مجدد...'), findsOneWidget);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(retryCount, 0);
    });

    testWidgets('honors reduced motion immediately at full opacity', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildSplashHarness(
          phase: BootPhase.loading,
          disableAnimations: true,
        ),
      );
      await tester.pump();

      for (final opacityWidget in tester.widgetList<Opacity>(
        find.byType(Opacity),
      )) {
        expect(opacityWidget.opacity, 1.0);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('fits compact mobile, desktop, and 1.3x text scale without overflow', (
      tester,
    ) async {
      const viewports = <Size>[
        Size(320, 568),
        Size(390, 844),
        Size(1280, 800),
      ];

      for (final size in viewports) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        for (final phase in [BootPhase.loading, BootPhase.failed]) {
          await tester.pumpWidget(
            MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: const TextScaler.linear(1.3),
              ),
              child: MaterialApp(
                theme: GymTheme.dark,
                home: GymSplashScreen(
                  phase: phase,
                  stage: BootStage.restoringSession,
                  showSlowHint: phase == BootPhase.loading,
                  failureReason: BootFailureReason.serverUnreachable,
                  showStageTexture: false,
                  onRetry: () {},
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 700));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or exception at $size in $phase',
          );
        }
      }
    });

    testWidgets('GymSplashExitVeil completes immediately under reduced motion', (
      tester,
    ) async {
      var completed = false;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: GymSplashExitVeil(
              onCompleted: () => completed = true,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(completed, isTrue);
    });

    testWidgets('GymSplashExitVeil dissolves and completes in normal motion', (
      tester,
    ) async {
      var completed = false;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: GymSplashExitVeil(
            onCompleted: () => completed = true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(completed, isTrue);
    });
  });
}
