import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/utils/localized_digits.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/socket_service.dart';
import 'package:gymaipro/core/user_facing_error.dart';
import 'package:gymaipro/ai/entitlement/coach_subscription_plan.dart';
import 'package:gymaipro/features/coach/presentation/widgets/coach_plan_purchase_sheet.dart';
import 'package:gymaipro/payment/services/wallet_service.dart';
import 'package:gymaipro/payment/widgets/wallet_overview.dart';
import 'package:gymaipro/payment/screens/payment_history_screen.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/chat/widgets/public_chat_widget.dart';
import 'package:gymaipro/workout_log/widgets/workout_trainer_supervision_card.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';
import 'package:gymaipro/workout_plan_builder/services/workout_program_service.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => respond(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body, [int status = 200]) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);

const _date = '2026-11-04T00:00:00.000Z';
Map<String, dynamic> get _price => {
  'id': 'price',
  'plan_id': 'coach_pro',
  'title': 'برنامه مربی هوشمند',
  'price_rial': 990000,
  'validity_days': 33,
  'features': <String>[],
  'is_active': true,
  'created_at': _date,
  'updated_at': _date,
};
Map<String, dynamic> get _wallet => {
  'id': 'wallet',
  'user_id': 'buyer',
  'balance': 2000000,
  'available_balance': 2000000,
  'created_at': _date,
  'updated_at': _date,
};
Map<String, dynamic> _quote([int discount = 0]) => {
  'original_amount': 990000,
  'final_amount': 990000 - discount,
  'discount_amount': discount,
  'validity_days': 33,
};

Widget _host(Widget child) => ScreenUtilInit(
  designSize: const Size(390, 844),
  builder: (_, __) => MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: child),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ApiClient.instance.init(baseUrl: 'http://localhost/api');
    await Future<void>.delayed(Duration.zero);
    final token =
        '${base64UrlEncode(utf8.encode('{}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': 'buyer', 'role': 'ATHLETE'})))}.fixture';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', token);
    ApiClient.instance.setToken(token);
    WalletService().clearCacheForLogout();
    SimpleProfileService.invalidateCache();
    WorkoutProgramService().clearMemoryCache();
  });
  tearDown(() {
    WorkoutProgramService().clearMemoryCache();
    ApiClient.instance.setToken(null);
    WalletService().clearCacheForLogout();
    SimpleProfileService.invalidateCache();
  });

  test(
    'Persian and Arabic phone keyboards and international prefixes work',
    () {
      for (final input in [
        '۰۹۱۲۳۴۵۶۷۸۹',
        '٠٩١٢٣٤٥٦٧٨٩',
        '+۹۸ ۹۱۲۳۴۵۶۷۸۹',
        '۰۰۹۸۹۱۲۳۴۵۶۷۸۹',
      ]) {
        expect(PhoneUtils.normalize(input), '09123456789');
        expect(PhoneUtils.isValid(PhoneUtils.normalize(input)), isTrue);
      }
    },
  );
  test(
    'Toman input preserves Persian amounts and rejects ambiguous fractions',
    () {
      expect(parseTomanAmount('۱۲۳٬۴۵۶'), 123456);
      expect(parseTomanAmount('١٢٣,٤٥٦'), 123456);
      expect(parseTomanAmount(' 10 000 '), 10000);
      for (final invalid in ['۱.۵', '۱٫۵', '-۱۰۰', 'abc', '']) {
        expect(parseTomanAmount(invalid), isNull);
      }
    },
  );
  test(
    'error messages keep useful business feedback without transport traces',
    () {
      DioException error(Object body, [int code = 400]) => DioException(
        requestOptions: RequestOptions(),
        response: Response(
          requestOptions: RequestOptions(),
          statusCode: code,
          data: body,
        ),
        type: DioExceptionType.badResponse,
      );
      expect(
        UserFacingError.message(error({'message': 'موجودی کیف پول کافی نیست'})),
        'موجودی کیف پول کافی نیست',
      );
      for (final raw in [
        'DioException: HTTP 400 invalid request',
        'خطا Exception stack at http://localhost',
        'خطا bearer secret',
      ]) {
        expect(
          UserFacingError.message(
            error({'message': raw}),
            fallback: 'دوباره تلاش کن',
          ),
          'دوباره تلاش کن',
        );
      }
      expect(
        UserFacingError.message(error({'message': 'Unauthorized'}, 401)),
        contains('دوباره وارد'),
      );
      expect(
        UserFacingError.message(
          DioException(
            requestOptions: RequestOptions(),
            type: DioExceptionType.connectionError,
          ),
        ),
        contains('اتصال'),
      );
    },
  );

  Future<ResponseBody> common(RequestOptions o) async {
    if (o.path.contains('profiles'))
      return _json([
        {'id': 'buyer', 'role': 'athlete'},
      ]);
    if (o.path.contains('ai_coach_plan_prices')) return _json([_price]);
    if (o.path.endsWith('wallets')) return _json([_wallet]);
    if (o.path.endsWith('/quote')) return _json(_quote());
    return _json([]);
  }

  void mockConnectivity(List<String>? results) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          results == null ? null : (_) async => results,
        );
  }

  test(
    'program cache round trip preserves source and server modification time',
    () {
      final updated = DateTime.utc(2026, 11, 1);
      final program = WorkoutProgram(
        name: 'مبتدی',
        sessions: [],
        generatedBy: 'gymai_starter',
        updatedAt: updated,
      );
      final cached = WorkoutProgram.fromJson(program.toJson());
      expect(cached.generatedBy, 'gymai_starter');
      expect(cached.updatedAt, updated);
      expect(cached.copyWith(name: 'همان برنامه').generatedBy, 'gymai_starter');
      expect(cached.isSelfServiceAi, isFalse);
    },
  );

  test('active program uses server row identity over embedded draft and isolates its cache', () async {
    const realId = '11111111-1111-4111-8111-111111111111';
    const draftId = '22222222-2222-4222-8222-222222222222';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'workout_program_$realId',
      jsonEncode({
        'id': draftId,
        'program_name': 'قدیمی',
        'sessions': <dynamic>[],
      }),
    );
    mockConnectivity(['wifi']);
    final row = <String, dynamic>{
      'id': realId,
      'user_id': 'buyer',
      'trainer_id': 'system-ai',
      'program_name': 'برنامه سرور',
      'created_at': _date,
      'updated_at': _date,
      'sent_at': _date,
      'expiry_date': null,
      'data': {
        'id': draftId,
        'program_name': 'نام داخل پیش‌نویس',
        'user_id': 'draft-owner',
        'generated_by': 'gymai_starter',
        'sessions': [
          {'day': 'جلسه اول', 'exercises': <dynamic>[]},
        ],
        'updated_at': '2030-01-01T00:00:00Z',
      },
    };
    var actor = 'buyer';
    ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
      if (o.path.contains('workout-programs'))
        return _json(actor == 'buyer' ? [row] : <dynamic>[]);
      return common(o);
    });
    final program = await WorkoutProgramService().getProgramById(realId);
    expect(program?.id, realId);
    expect(program?.name, 'برنامه سرور');
    expect(program?.userId, 'buyer');
    expect(program?.trainerId, 'system-ai');
    expect(program?.generatedBy, 'gymai_starter');
    expect(program?.updatedAt, DateTime.parse(_date));
    expect(
      prefs.getKeys().where(
        (k) => k.startsWith('workout_program_v2_') && k.endsWith(realId),
      ),
      hasLength(1),
    );
    actor = 'other';
    final token =
        '${base64UrlEncode(utf8.encode('{}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': 'other', 'role': 'ATHLETE'})))}.fixture';
    await prefs.setString('access_token', token);
    ApiClient.instance.setToken(token);
    SimpleProfileService.invalidateCache();
    expect(await WorkoutProgramService().getProgramById(realId), isNull);
    mockConnectivity(null);
  });

  test(
    'an unknown offline program never becomes a generated empty program',
    () async {
      mockConnectivity(['none']);
      ApiClient.instance.dio.httpClientAdapter = _Adapter(common);
      expect(await WorkoutProgramService().getProgramById('missing'), isNull);
      mockConnectivity(null);
    },
  );

  testWidgets('coupon edit blocks checkout until server confirms new amount', (
    tester,
  ) async {
    final quotes = <String?>[];
    final checkouts = <Map<String, dynamic>>[];
    ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
      if (o.path.endsWith('/quote')) {
        final code = (o.data as Map)['discountCode'] as String?;
        quotes.add(code);
        return _json(_quote(code == 'SAVE' ? 90000 : 0));
      }
      if (o.path.endsWith('/checkout')) {
        checkouts.add(Map<String, dynamic>.from(o.data as Map));
        return _json({'success': false, 'error': 'موجودی کافی نیست'});
      }
      return common(o);
    });
    await tester.pumpWidget(
      _host(
        const CoachPlanPurchaseSheet(
          currentPlan: CoachSubscriptionPlan.free,
          openProgramBuilderOnSuccess: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('مبلغ قابل پرداخت:'), findsOneWidget);
    expect(quotes, [null]);
    await tester.ensureVisible(find.text('کد تخفیف داری؟'));
    await tester.tap(find.text('کد تخفیف داری؟'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'save');
    await tester.pumpAndSettle();
    expect(find.textContaining('برای دیدن مبلغ نهایی'), findsOneWidget);
    expect(checkouts, isEmpty);
    await tester.ensureVisible(find.text('اعمال کد تخفیف'));
    await tester.tap(find.text('اعمال کد تخفیف'));
    await tester.pumpAndSettle();
    expect(quotes, [null, 'SAVE']);
    expect(find.textContaining('تخفیف اعمال‌شده:'), findsOneWidget);
    final pay = find.textContaining('از کیف پول');
    await tester.ensureVisible(pay);
    await tester.tap(pay);
    await tester.pumpAndSettle();
    expect(checkouts, hasLength(1));
    expect(checkouts.single['expectedAmountRial'], 900000);
    expect(checkouts.single['discountCode'], 'SAVE');
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('موجودی کافی نیست'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an outdated coupon response cannot re-enable checkout', (
    tester,
  ) async {
    final delayed = Completer<ResponseBody>();
    ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
      if (o.path.endsWith('/quote') && (o.data as Map)['discountCode'] == 'OLD')
        return delayed.future;
      return common(o);
    });
    await tester.pumpWidget(
      _host(
        const CoachPlanPurchaseSheet(currentPlan: CoachSubscriptionPlan.free),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('کد تخفیف داری؟'));
    await tester.tap(find.text('کد تخفیف داری؟'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'OLD');
    await tester.pump();
    await tester.ensureVisible(find.text('اعمال کد تخفیف'));
    await tester.tap(find.text('اعمال کد تخفیف'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'NEW');
    delayed.complete(_json(_quote(900000)));
    await tester.pumpAndSettle();
    expect(find.textContaining('تخفیف اعمال‌شده:'), findsNothing);
    expect(find.textContaining('مبلغ قابل پرداخت:'), findsNothing);
    expect(find.textContaining('برای دیدن مبلغ نهایی'), findsOneWidget);
  });

  testWidgets(
    'unavailable pricing offers a retry and free workout, no checkout',
    (tester) async {
      ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
        if (o.path.contains('ai_coach_plan_prices')) return _json([]);
        return common(o);
      });
      await tester.pumpWidget(
        _host(
          const CoachPlanPurchaseSheet(currentPlan: CoachSubscriptionPlan.free),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('بررسی دوباره'), findsOneWidget);
      expect(find.text('شروع تمرین رایگان'), findsOneWidget);
      expect(find.textContaining('از کیف پول'), findsNothing);
    },
  );

  for (final source in ['starter', 'ai', 'personal']) {
    testWidgets(
      '$source program shows the intended coach and free-program label',
      (tester) async {
        ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
          if (o.path.contains('profiles'))
            return _json([
              {
                'id': 'system-ai',
                'username': 'gymai_trainer',
                'first_name': 'جیم اِی آی',
                'role': 'trainer',
              },
            ]);
          return _json([
            {
              'id': 'program',
              'user_id': 'buyer',
              'trainer_id': source == 'personal' ? 'buyer' : 'system-ai',
              'data': {
                if (source == 'starter') 'generated_by': 'gymai_starter',
                if (source == 'ai') 'is_self_service_ai': true,
              },
            },
          ]);
        });
        final program = WorkoutProgram(
          name: 'برنامه من',
          sessions: [WorkoutSession(day: 'جلسه اول', exercises: [])],
        );
        WorkoutSession? selected;
        await tester.pumpWidget(
          _host(
            WorkoutTrainerSupervisionCard(
              programId: 'program',
              selectedProgram: program,
              selectedSession: null,
              onSessionSelected: (s) => selected = s,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            source == 'starter'
                ? 'مربی هوشمند · برنامهٔ رایگان'
                : source == 'ai'
                ? 'مربی هوشمند برنامه'
                : 'منبع برنامه',
          ),
          findsOneWidget,
        );
        expect(
          find.text(source != 'personal' ? 'جیم اِی آی' : 'برنامه شخصی شما'),
          findsOneWidget,
        );
        if (source != 'personal') {
          final avatar = find.byWidgetPredicate(
            (w) =>
                w is Image &&
                w.image is AssetImage &&
                (w.image as AssetImage).assetName == 'images/GymAI.jpg',
          );
          expect(avatar, findsOneWidget);
        }
        await tester.tap(find.text('جلسه اول'));
        expect(selected, same(program.sessions.first));
      },
    );
  }

  testWidgets('session selection stays usable while source information loads', (
    tester,
  ) async {
    final pending = Completer<ResponseBody>();
    ApiClient.instance.dio.httpClientAdapter = _Adapter((o) => pending.future);
    final program = WorkoutProgram(
      name: 'برنامه من',
      sessions: [WorkoutSession(day: 'جلسه اول', exercises: [])],
    );
    WorkoutSession? selected;
    await tester.pumpWidget(
      _host(
        WorkoutTrainerSupervisionCard(
          programId: 'program',
          selectedProgram: program,
          selectedSession: null,
          onSessionSelected: (s) => selected = s,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('جلسه اول'));
    expect(selected, same(program.sessions.first));
    pending.complete(_json([]));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'public chat distinguishes a connection failure from an empty room and retries',
    (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => ['wifi'],
      );
      await ConnectivityService.instance.checkNow();
      var fail = true;
      ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
        if (o.path == '/chat/public/messages')
          return fail
              ? _json({'message': 'ارتباط برقرار نشد'}, 503)
              : _json({'conversationId': 'fixture-room', 'items': <dynamic>[]});
        return common(o);
      });
      await tester.pumpWidget(_host(const PublicChatWidget(isActive: false)));
      await tester.pumpAndSettle();
      expect(find.text('پیام‌ها دریافت نشدند'), findsOneWidget);
      expect(find.text('اتاق هنوز ساکت است'), findsNothing);
      fail = false;
      final retry = find.widgetWithText(TextButton, 'دریافت دوبارهٔ پیام‌ها');
      expect(tester.widget<TextButton>(retry).onPressed, isNotNull);
      await tester.tap(retry);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('اتاق هنوز ساکت است'), findsOneWidget);
      expect(find.text('پیام‌ها دریافت نشدند'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 300));
      SocketService.instance.disconnect();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        null,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'full transaction history reports fetch failure instead of an empty account',
    (tester) async {
      ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
        if (o.path.contains('wallet_transactions'))
          return _json({'message': 'دریافت تاریخچه ناموفق بود'}, 503);
        return common(o);
      });
      await tester.pumpWidget(_host(const PaymentHistoryScreen()));
      await tester.pumpAndSettle();
      expect(find.text('تاریخچه تراکنش‌ها بارگذاری نشد'), findsOneWidget);
      expect(find.text('هنوز تراکنشی انجام نداده‌اید'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'failed history keeps balance and offers retry instead of false empty',
    (tester) async {
      var fail = true;
      ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
        if (o.path.contains('wallet_transactions'))
          return fail
              ? _json({'message': 'سرویس در دسترس نیست'}, 503)
              : _json([]);
        return common(o);
      });
      await tester.pumpWidget(
        _host(const WalletOverview(includeGatewayPayments: false)),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('موجودی کیف پول قابل مشاهده است'),
        findsOneWidget,
      );
      expect(find.text('هنوز تراکنشی ثبت نشده'), findsNothing);
      expect(find.text('کیف پول در دسترس نیست'), findsNothing);
      fail = false;
      await tester.ensureVisible(find.text('دریافت دوبارهٔ تاریخچه'));
      await tester.tap(find.text('دریافت دوبارهٔ تاریخچه'));
      await tester.pumpAndSettle();
      expect(find.text('هنوز تراکنشی ثبت نشده'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
