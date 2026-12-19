import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/auth/widgets/auth_otp_field.dart';

void main() {
  testWidgets('SMS controller survives rebuild, replacement and field disposal', (tester) async {
    final first = TextEditingController();
    final second = TextEditingController(text: '654321');
    final changes = <String>[];

    Future<void> show(TextEditingController controller, {bool enabled = true}) =>
        tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (context, child) => MaterialApp(
            home: Scaffold(body: AuthOtpField(
              controller: controller,
              enabled: enabled,
              onChanged: changes.add,
            )),
          ),
        ));

    await show(first);
    first.text = '123456'; // The same update path used by SMS autofill.
    await tester.pump();
    expect(changes, contains('123456'));
    for (final digit in '123456'.split('')) {
      expect(find.text(digit), findsOneWidget);
    }

    await show(first, enabled: false);
    expect(first.text, '123456');
    await show(second);
    first.clear();
    expect(second.text, '654321');
    await tester.pumpWidget(const SizedBox.shrink());
    first.text = '111111';
    second.text = '222222';
    expect(tester.takeException(), isNull);
    first.dispose();
    second.dispose();
  });

  testWidgets('keyboard input accepts six digits and rejects other characters', (tester) async {
    final controller = TextEditingController();
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, child) => MaterialApp(
        home: Scaffold(body: AuthOtpField(
          controller: controller,
          enabled: true,
          onChanged: (_) {},
        )),
      ),
    ));
    await tester.enterText(find.byType(EditableText), '12x34567');
    await tester.pump();
    expect(controller.text, '123456');
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('accepts Persian and Arabic digits and pasted codes cleanly', (
    tester,
  ) async {
    final controller = TextEditingController();
    final changes = <String>[];

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (context, child) => MaterialApp(
          home: Scaffold(
            body: AuthOtpField(
              controller: controller,
              enabled: true,
              onChanged: changes.add,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(EditableText), '۳۰۸ ۷۹۷');
    await tester.pump();
    expect(controller.text, '308797');
    expect(changes.last, '308797');

    await tester.enterText(find.byType(EditableText), 'کد: ٠٩١٢٣٤');
    await tester.pump();
    expect(controller.text, '091234');

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });
}
