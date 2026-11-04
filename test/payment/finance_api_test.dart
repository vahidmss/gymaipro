import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/payment/services/pending_direct_payment_tracker.dart';
import 'package:gymaipro/ai/models/progress_analysis.dart';
import 'package:gymaipro/ai/services/progress_analysis_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:gymaipro/ai/models/ai_chat_message.dart';
import 'package:gymaipro/ai/services/openai_coach_turn.dart';
import 'package:gymaipro/ai/tools/coach_chat_tool_executor.dart';

class _ToolExecutor extends CoachChatToolExecutor {
  @override
  Future<String> execute({
    required String name,
    required String userId,
    Map<String, Object?> arguments = const {},
  }) async => '{"fixture":"owned"}';
}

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

ResponseBody _json(Object body) => ResponseBody.fromString(
  jsonEncode(body),
  200,
  headers: {
    Headers.contentTypeHeader: ['application/json'],
  },
);
String _token(String user) =>
    '${base64UrlEncode(utf8.encode('{}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': user, 'phone': 'fixture', 'role': 'ATHLETE'})))}.fixture';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  Future<void> login(String id) async {
    await prefs.setString('access_token', _token(id));
    ApiClient.instance.setToken(_token(id));
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    ApiClient.instance.init(baseUrl: 'http://localhost/api');
    await Future<void>.delayed(Duration.zero);
    await login('buyer');
  });
  tearDown(() => ApiClient.instance.setToken(null));

  test(
    'receipt recovery keeps an unpaid order pending and rejects another kind',
    () async {
      ApiClient.instance.dio.httpClientAdapter = _Adapter((options) async {
        if (options.method == 'POST')
          return _json({'success': false, 'error': 'Not paid'});
        return _json({
          'kind': 'WALLET_TOPUP',
          'status': 'pending',
          'paid': false,
          'trackId': '1234',
        });
      });
      final receipt = await FinanceApi.recoverReceipt(
        'unpaid',
        kind: 'WALLET_TOPUP',
      );
      expect(receipt['status'], 'pending');
      expect(receipt['paid'], isFalse);
      await expectLater(
        FinanceApi.recoverReceipt('unpaid', kind: 'COACH_PLAN'),
        throwsA(isA<Exception>()),
      );
    },
  );

  test('coach proxy sends tool results and soft streaming through the NestJS route', () async {
    dotenv.loadFromString(envString: 'OPENAI_USE_PROXY=true');
    final requests = <Map<String, dynamic>>[];
    ApiClient.instance.dio.httpClientAdapter = _Adapter((options) async {
      expect(options.path, '/functions/openai-chat');
      expect(options.receiveTimeout, const Duration(seconds: 95));
      final body = Map<String, dynamic>.from(options.data as Map);
      requests.add(body);
      expect(body['stream'], false);
      expect(body['feature'], 'coach_chat');
      expect(body['expectedUserId'], 'buyer');
      return _json({
        'choices': [
          {
            'message': requests.length == 1
                ? {
                    'content': null,
                    'tool_calls': [
                      {
                        'id': 'call_fixture',
                        'type': 'function',
                        'function': {
                          'name': 'get_today_workout',
                          'arguments': '{}',
                        },
                      },
                    ],
                  }
                : {'content': 'Fixture reply'},
          },
        ],
      });
    });
    final turn = OpenAiCoachTurn(
      settings: const ChatSettings(streamResponse: true),
      toolExecutor: _ToolExecutor(),
    );
    final reply = await turn
        .run(
          userId: 'buyer',
          messages: [ChatMessage.user(content: 'Fixture')],
          systemPrompt: 'Fixture',
        )
        .join();
    expect(reply, 'Fixture reply');
    expect(requests, hasLength(2));
    expect(requests[0]['requestKey'], requests[1]['requestKey']);
    expect(
      (requests[1]['messages'] as List).last['tool_call_id'],
      'call_fixture',
    );
    final plain = await turn
        .run(
          userId: 'buyer',
          messages: [ChatMessage.user(content: 'Fixture')],
          systemPrompt: 'Fixture',
          enableTools: false,
        )
        .join();
    expect(plain, 'Fixture reply');
    expect(requests, hasLength(3));
  });

  test(
    'concurrent taps share one request, failed retry retains its owned key',
    () async {
      final keys = <String>[];
      var attempt = 0;
      ApiClient.instance.dio.httpClientAdapter = _Adapter((options) async {
        keys.add((options.data as Map)['requestKey'] as String);
        expect((options.data as Map)['expectedUserId'], 'buyer');
        expect((options.data as Map)['amountRial'], 123456);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (++attempt == 1)
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          );
        return _json({'success': true, 'status': 'completed'});
      });
      final body = {
        'kind': 'WALLET_TOPUP',
        'paymentMethod': 'wallet',
        'amountRial': 123456,
      };
      final results = await Future.wait([
        FinanceApi.command('checkout', body),
        FinanceApi.command('checkout', body),
      ]);
      expect(attempt, 1);
      expect(results.every((r) => r['success'] == false), isTrue);
      expect(
        (await FinanceApi.command('checkout', body))['status'],
        'completed',
      );
      expect(keys[1], keys[0]);
      await FinanceApi.command('checkout', body);
      expect(keys[2], isNot(keys[1]));
    },
  );

  test(
    'pending checkout retains intent and never passes the completed check',
    () async {
      final keys = <String>[];
      ApiClient.instance.dio.httpClientAdapter = _Adapter((options) async {
        if (options.method == 'POST')
          keys.add((options.data as Map)['requestKey'] as String);
        return _json({'success': true, 'status': 'pending', 'paid': false});
      });
      final body = {'kind': 'COACH_PLAN', 'paymentMethod': 'wallet'};
      await FinanceApi.command('checkout', body);
      await FinanceApi.command('checkout', body);
      expect(keys[0], keys[1]);
      expect(await FinanceApi.completed('pending-fixture'), isFalse);
    },
  );

  test(
    'late response after account switch cannot complete the old purchase UI',
    () async {
      final started = Completer<void>(), release = Completer<void>();
      ApiClient.instance.dio.httpClientAdapter = _Adapter((options) async {
        started.complete();
        await release.future;
        return _json({'success': true, 'status': 'completed'});
      });
      final pending = FinanceApi.command('checkout', {
        'kind': 'COACH_PLAN',
        'paymentMethod': 'wallet',
        'sku': 'owned-fixture',
      });
      await started.future;
      await login('second');
      release.complete();
      expect((await pending)['success'], isFalse);
    },
  );

  test('corrupt intent metadata is replaced and pending return belongs to its owner', () async {
    ApiClient.instance.dio.httpClientAdapter = _Adapter(
      (options) async => _json({'success': true, 'status': 'pending'}),
    );
    final body = {
      'kind': 'COACH_PLAN',
      'paymentMethod': 'wallet',
      'sku': 'corrupt-fixture',
    };
    await FinanceApi.command('checkout', body);
    final key = prefs.getKeys().singleWhere(
      (k) => k.startsWith('finance_intent_'),
    );
    await prefs.setString(key, '{"id":2,"at":"invalid"}');
    expect((await FinanceApi.command('checkout', body))['success'], isTrue);
    await PendingDirectPaymentTracker.instance.track(
      type: 'coach_plan',
      transactionId: 'owned',
      trackId: '1234',
    );
    await login('second');
    expect(await PendingDirectPaymentTracker.instance.load(), isNull);
    await PendingDirectPaymentTracker.instance.clear();
    await login('buyer');
    expect(
      (await PendingDirectPaymentTracker.instance.load())?.transactionId,
      'owned',
    );
  });

  test(
    'local progress history and current analysis never cross accounts',
    () async {
      final storage = ProgressAnalysisStorageService();
      final analysis = ProgressAnalysis(
        userId: 'buyer',
        analysisResult: 'Private fixture',
        periodDays: 30,
        analysisDate: DateTime(2026),
      );
      await storage.saveAnalysisLocally(analysis);
      expect(await storage.getLocalAnalyses(), hasLength(1));
      await login('second');
      expect(await storage.getLocalAnalyses(), isEmpty);
      expect(await storage.getCurrentAnalysis(), isNull);
      await storage.saveAnalysisLocally(analysis);
      expect(await storage.getLocalAnalyses(), isEmpty);
      await storage.clearLocalAnalyses();
      await login('buyer');
      expect((await storage.getCurrentAnalysis())?.userId, 'buyer');
    },
  );
}
