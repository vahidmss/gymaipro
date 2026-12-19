import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/auth/screens/smart_auth_screen.dart';
import 'package:gymaipro/auth/services/smart_auth_gateway.dart';
import 'package:gymaipro/auth/widgets/auth_otp_field.dart';
import 'package:gymaipro/auth/widgets/smart_auth_step_views.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';

class _FakeSmartAuthGateway extends SmartAuthGateway {
  new({
    this.sendOutcome = const SendOtpOutcome(success: true),
    this.verifyOutcome = const VerifyOtpOutcome(success: true),
    Set<String>? takenUsernames,
  }) : takenUsernames = takenUsernames ?? <String>{'taken_user'};

  final SendOtpOutcome sendOutcome;
  final VerifyOtpOutcome verifyOutcome;
  final Set<String> takenUsernames;

  final List<String> sentPhones = <String>[];
  final List<(String, String)> verifiedPairs = <(String, String)>[];
  final List<String> checkedUsernames = <String>[];

  @override
  Future<SendOtpOutcome> sendOtp(String normalizedPhone) async {
    sentPhones.add(normalizedPhone);
    return sendOutcome;
  }

  @override
  Future<VerifyOtpOutcome> verifyOtp(
    String normalizedPhone,
    String code,
  ) async {
    verifiedPairs.add((normalizedPhone, code));
    return verifyOutcome;
  }

  @override
  Future<bool> finalizeExistingUserSignIn(String normalizedPhone) async => true;

  @override
  Future<bool> checkUsernameUnique(String username) async {
    checkedUsernames.add(username);
    return !takenUsernames.contains(username);
  }
}

Widget _wrapSmartAuth({
  required SmartAuthGateway gateway,
  SmartAuthStep initialStep = SmartAuthStep.phone,
  String initialPhone = '',
  Size size = const Size(390, 844),
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  VoidCallback? onExistingSignedIn,
  void Function(String phone, String username)? onNewUserReady,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: textScaler,
      disableAnimations: disableAnimations,
    ),
    child: MaterialApp(
      theme: GymTheme.dark,
      home: SmartAuthScreen(
        gateway: gateway,
        initialStep: initialStep,
        initialPhone: initialPhone,
        showStageTexture: false,
        enableSmsAutofill: false,
        onExistingUserSignedIn: onExistingSignedIn,
        onNewUserReadyForProfile: onNewUserReady,
      ),
    ),
  );
}

void main() {
  group('SmartUsernameRules', () {
    test('enforces backend RegisterDto compatibility (3-20 chars, no hyphen)', () {
      expect(SmartUsernameRules.validate('ali_fit99'), isNull);
      expect(SmartUsernameRules.validate('A12'), isNull);
      expect(SmartUsernameRules.validate('ali-fit'), isNotNull);
      expect(SmartUsernameRules.validate('123ali'), isNotNull);
      expect(SmartUsernameRules.validate('ab'), isNotNull);
      expect(SmartUsernameRules.validate('a' * 21), isNotNull);
      expect(SmartUsernameRules.validate('علی_فیت'), isNotNull);
    });
  });

  group('SmartAuthScreen', () {
    testWidgets('existing user: Persian phone -> OTP -> direct sign in', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final gateway = _FakeSmartAuthGateway();
      var signedIn = false;

      await tester.pumpWidget(
        _wrapSmartAuth(
          gateway: gateway,
          onExistingSignedIn: () => signedIn = true,
        ),
      );

      expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey<String>('smart_auth_phone_field')),
        '۰۹۱۲ ۳۴۵ ۶۷۸۹',
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey<String>('smart_auth_send_otp_btn')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(gateway.sentPhones, <String>['09123456789']);
      expect(find.text('کد تایید را وارد کنید'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(AuthOtpField),
          matching: find.byType(EditableText),
        ),
        '۳۰۸۷۹۷',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(gateway.verifiedPairs, <(String, String)>[
        ('09123456789', '308797'),
      ]);
      expect(signedIn, isTrue);
    });

    testWidgets(
      'new user: auto-detects isNewUser -> username uniqueness -> profile flow',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final gateway = _FakeSmartAuthGateway(
          verifyOutcome: const VerifyOtpOutcome(
            success: true,
            isNewUser: true,
          ),
        );
        String? readyPhone;
        String? readyUsername;

        await tester.pumpWidget(
          _wrapSmartAuth(
            gateway: gateway,
            initialStep: SmartAuthStep.otp,
            initialPhone: '09123456789',
            onNewUserReady: (phone, username) {
              readyPhone = phone;
              readyUsername = username;
            },
          ),
        );
        await tester.pump();

        await tester.enterText(find.byType(EditableText).first, '654321');
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('انتخاب نام کاربری'), findsOneWidget);

        // Taken username shows inline error.
        await tester.enterText(
          find.byKey(const ValueKey<String>('smart_auth_username_field')),
          'taken_user',
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(
          find.text('این نام کاربری قبلاً انتخاب شده است.'),
          findsOneWidget,
        );

        // Available username unlocks continuation to profile completion.
        await tester.enterText(
          find.byKey(const ValueKey<String>('smart_auth_username_field')),
          'ali_fit99',
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
        expect(find.text('این نام کاربری آزاد است.'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('smart_auth_complete_username_btn')),
        );
        await tester.pump(const Duration(milliseconds: 200));

        expect(readyPhone, '09123456789');
        expect(readyUsername, 'ali_fit99');
      },
    );

    testWidgets('shows inline validation and backend OTP failure cleanly', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final gateway = _FakeSmartAuthGateway(
        verifyOutcome: const VerifyOtpOutcome(
          success: false,
          errorMessage: 'کد تایید اشتباه است.',
        ),
      );

      await tester.pumpWidget(_wrapSmartAuth(gateway: gateway));

      // Invalid phone blocked locally without hitting network.
      await tester.enterText(
        find.byKey(const ValueKey<String>('smart_auth_phone_field')),
        '0912',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('smart_auth_send_otp_btn')),
      );
      await tester.pump();
      expect(gateway.sentPhones, isEmpty);
      expect(
        find.text('شماره موبایل معتبر نیست (مثال: 09123456789).'),
        findsOneWidget,
      );

      // Valid phone advances to OTP, wrong code shows inline error.
      await tester.enterText(
        find.byKey(const ValueKey<String>('smart_auth_phone_field')),
        '09123456789',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('smart_auth_send_otp_btn')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.enterText(
        find.descendant(
          of: find.byType(AuthOtpField),
          matching: find.byType(EditableText),
        ),
        '000000',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.text('کد تایید اشتباه است.'), findsOneWidget);

      // Edit phone returns to phone step preserving number.
      await tester.tap(find.text('ویرایش شماره'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);
      final phoneField = tester.widget<TextField>(
        find.byKey(const ValueKey<String>('smart_auth_phone_field')),
      );
      expect(phoneField.controller?.text, '09123456789');
    });

    testWidgets('shows backend sendOtp error inline without advancing', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final gateway = _FakeSmartAuthGateway(
        sendOutcome: const SendOtpOutcome(
          success: false,
          errorMessage: 'لطفاً چند ثانیه صبر کنید.',
        ),
      );

      await tester.pumpWidget(_wrapSmartAuth(gateway: gateway));

      await tester.enterText(
        find.byKey(const ValueKey<String>('smart_auth_phone_field')),
        '09123456789',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('smart_auth_send_otp_btn')),
      );
      await tester.pump();

      expect(find.text('لطفاً چند ثانیه صبر کنید.'), findsOneWidget);
      expect(find.text('ورود یا ثبت‌نام'), findsOneWidget);
    });

    testWidgets('zero sub-13px text and zero overflow across viewports & 1.3x', (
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

        for (final step in SmartAuthStep.values) {
          await tester.pumpWidget(
            _wrapSmartAuth(
              gateway: _FakeSmartAuthGateway(),
              initialStep: step,
              initialPhone: '09123456789',
              size: size,
              textScaler: const TextScaler.linear(1.3),
              disableAnimations: true,
            ),
          );
          await tester.pump();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error at $size in $step',
          );

          for (final textWidget in tester.widgetList<Text>(find.byType(Text))) {
            final fontSize = textWidget.style?.fontSize;
            if (fontSize != null) {
              expect(
                fontSize,
                greaterThanOrEqualTo(13),
                reason: 'SmartAuth $step must not render text below 13px',
              );
            }
          }
        }
      }
    });
  });
}
