import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CallbackAdapter implements HttpClientAdapter {
  CallbackAdapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancel,
  ) => respond(options);
  @override
  void close({bool force = false}) {}
}

ResponseBody jsonResponse(Object data, [int status = 200]) =>
    ResponseBody.fromString(
      jsonEncode(data),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late Dio refresh;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'access_token': 'old',
      'refresh_token': 'refresh-old',
    });
    prefs = await SharedPreferences.getInstance();
    refresh = Dio(BaseOptions(baseUrl: 'http://localhost/api'));
    ApiClient.instance.init(
      baseUrl: 'http://localhost/api',
      refreshClient: refresh,
    );
    await Future<void>.delayed(Duration.zero);
  });
  test('a late private response is rejected after switching accounts', () async {
    String token(String id) => '${base64UrlEncode(utf8.encode('{}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': id, 'phone': 'fixture', 'role': 'ATHLETE'})))}.signature';
    await prefs.setString('access_token', token('first'));
    ApiClient.instance.setToken(token('first'));
    final started = Completer<void>(), release = Completer<void>();
    ApiClient.instance.dio.httpClientAdapter = CallbackAdapter((_) async {
      started.complete();
      await release.future;
      return jsonResponse([{'id': 'first', 'medical_conditions': 'private fixture'}]);
    });
    final pending = BackendClient.instance.from('profiles').select();
    final completed = expectLater(pending, throwsA(isA<BackendException>()));
    await started.future;
    await prefs.setString('access_token', token('second'));
    ApiClient.instance.setToken(token('second'));
    release.complete();
    await completed;
  });
  test(
    'concurrent 401 responses share a refresh and retry with the new access token',
    () async {
      var refreshes = 0, requests = 0;
      final bothFailed = Completer<void>();
      refresh.httpClientAdapter = CallbackAdapter((_) async {
        refreshes++;
        await bothFailed.future;
        return jsonResponse({
          'accessToken': 'new',
          'refreshToken': 'refresh-new',
        });
      });
      ApiClient.instance.dio.httpClientAdapter = CallbackAdapter((r) async {
        if (r.headers['Authorization'] == 'Bearer old') {
          requests++;
          if (requests == 2) bothFailed.complete();
          return jsonResponse({}, 401);
        }
        expect(r.headers['Authorization'], 'Bearer new');
        return jsonResponse({'ok': true});
      });
      final responses = await Future.wait([
        ApiClient.instance.get<dynamic>('/one'),
        ApiClient.instance.get<dynamic>('/two'),
      ]);
      expect(responses.every((r) => r.statusCode == 200), isTrue);
      expect(refreshes, 1);
      expect(prefs.getString('refresh_token'), 'refresh-new');
    },
  );
  test('late refresh cannot restore a signed-out session', () async {
    final started = Completer<void>(), release = Completer<void>();
    refresh.httpClientAdapter = CallbackAdapter((_) async {
      started.complete();
      await release.future;
      return jsonResponse({
        'accessToken': 'late',
        'refreshToken': 'late-refresh',
      });
    });
    final pending = ApiClient.instance.refreshAccessToken();
    await started.future;
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    ApiClient.instance.setToken(null);
    release.complete();
    expect(await pending, isFalse);
    expect(ApiClient.instance.accessToken, isNull);
    expect(prefs.getString('access_token'), isNull);
  });
  test('rejected refresh clears the invalid session', () async {
    refresh.httpClientAdapter = CallbackAdapter(
      (_) async => jsonResponse({}, 401),
    );
    expect(await ApiClient.instance.refreshAccessToken(), isFalse);
    expect(prefs.getString('refresh_token'), isNull);
    expect(ApiClient.instance.accessToken, isNull);
  });
  test(
    'temporary refresh network failure preserves the session for retry',
    () async {
      refresh.httpClientAdapter = CallbackAdapter(
        (r) async => throw DioException(
          requestOptions: r,
          type: DioExceptionType.connectionTimeout,
        ),
      );
      expect(await ApiClient.instance.refreshAccessToken(), isFalse);
      expect(prefs.getString('refresh_token'), 'refresh-old');
    },
  );
}
