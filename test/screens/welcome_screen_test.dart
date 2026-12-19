import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';
import 'package:gymaipro/screens/welcome_screen.dart';

Widget _buildWelcomeHarness({
  Key? welcomeKey,
  bool jumpToLastPage = false,
  bool disableAnimations = false,
  Size size = const Size(390, 844),
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      disableAnimations: disableAnimations,
      textScaler: textScaler,
    ),
    child: MaterialApp(
      theme: GymTheme.dark,
      home: WelcomeScreen(
        key: welcomeKey,
        jumpToLastPage: jumpToLastPage,
        showStageTexture: false,
      ),
      routes: <String, WidgetBuilder>{
        '/login': (_) => const Scaffold(body: Text('LOGIN_ROUTE')),
        '/register': (_) => const Scaffold(body: Text('REGISTER_ROUTE')),
      },
    ),
  );
}

void main() {
  group('WelcomeScreen', () {
    testWidgets('navigates cleanly across 3 slides and preserves CTA geometry', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildWelcomeHarness());
      await tester.pumpAndSettle();

      // Slide 1
      expect(find.text('تمرین دقیق، با مربی هوشمند'), findsOneWidget);
      expect(find.text('پرس سینه هالتر'), findsOneWidget);
      expect(find.text('ادامه'), findsOneWidget);
      final slide1ButtonTop = tester.getTopLeft(find.byType(FilledButton)).dy;

      // Advance to Slide 2
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('تغذیه و پیشرفت در یک نگاه'), findsOneWidget);
      expect(find.text('۲٬۴۵۰'), findsOneWidget);
      final slide2ButtonTop = tester.getTopLeft(find.byType(FilledButton)).dy;
      expect(slide2ButtonTop, closeTo(slide1ButtonTop, 0.5));

      // Advance to Slide 3
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('همراهی با مربیان تأییدشده'), findsOneWidget);
      expect(find.text('آرش رادمهر'), findsOneWidget);
      expect(find.text('شروع رایگان'), findsOneWidget);
      final slide3ButtonTop = tester.getTopLeft(find.byType(FilledButton)).dy;
      expect(
        slide3ButtonTop,
        closeTo(slide1ButtonTop, 0.5),
        reason: 'Primary CTA must not jump vertically on the final slide',
      );
    });

    testWidgets('skip jumps to final slide and CTAs route to register/login', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildWelcomeHarness());
      await tester.pumpAndSettle();

      await tester.tap(find.text('رد کردن'));
      await tester.pumpAndSettle();
      expect(find.text('شروع رایگان'), findsOneWidget);

      await tester.tap(find.text('شروع رایگان'));
      await tester.pumpAndSettle();
      expect(find.text('REGISTER_ROUTE'), findsOneWidget);
    });

    testWidgets('jumpToLastPage opens directly on slide 3 and routes to login', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildWelcomeHarness(jumpToLastPage: true));
      await tester.pumpAndSettle();

      expect(find.text('شروع رایگان'), findsOneWidget);
      await tester.tap(find.text('حساب کاربری دارید؟ ورود'));
      await tester.pumpAndSettle();
      expect(find.text('LOGIN_ROUTE'), findsOneWidget);
    });

    testWidgets('top header login button works immediately on slide 1', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildWelcomeHarness());
      await tester.pumpAndSettle();

      await tester.tap(find.text('ورود'));
      await tester.pumpAndSettle();
      expect(find.text('LOGIN_ROUTE'), findsOneWidget);
    });

    testWidgets('never renders sub-13px text across slides', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(_buildWelcomeHarness(disableAnimations: true));
      await tester.pumpAndSettle();

      for (var i = 0; i < 3; i++) {
        for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
          final size = textWidget.style?.fontSize;
          if (size != null) {
            expect(
              size,
              greaterThanOrEqualTo(13),
              reason: 'Welcome slide $i must not render text smaller than 13px',
            );
          }
        }
        if (i < 2) {
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
        }
      }
    });

    testWidgets('fits compact mobile, flagship mobile, desktop, and 1.3x text', (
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

        for (final jumpLast in [false, true]) {
          await tester.pumpWidget(
            _buildWelcomeHarness(
              welcomeKey: ValueKey<String>('$size-$jumpLast'),
              size: size,
              jumpToLastPage: jumpLast,
              textScaler: const TextScaler.linear(1.3),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error at $size (jumpLast=$jumpLast)',
          );
        }
      }
    });
  });
}
