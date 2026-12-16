import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/app_api_bridge.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/client_secret_guard.dart';
import 'package:gymaipro/core/web_proxy_url.dart';
import 'package:gymaipro/services/apk_install_service.dart';
import 'package:gymaipro/services/otp_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  String response = '{}';
  int status = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      response,
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late RecordingAdapter adapter;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ApiClient.instance.setToken(null);
    ApiClient.instance.init(baseUrl: 'http://localhost:3000/api');
    adapter = RecordingAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
    await Future<void>.delayed(Duration.zero);
  });

  test('insert/select/single preserves the write and payload', () async {
    adapter.response = '{"id":"log-1","sessions":[]}';
    final row = await BackendClient.instance
        .from('workout_daily_logs')
        .insert({'log_date': '2026-11-03', 'sessions': []})
        .select()
        .single();
    expect(adapter.requests.single.method, 'POST');
    expect(adapter.requests.single.path, '/client/workout-daily-logs');
    expect(adapter.requests.single.data['log_date'], '2026-11-03');
    expect(row['id'], 'log-1');
  });

  test(
    'profile update/select uses PATCH and returns a list to existing callers',
    () async {
      adapter.response = '{"id":"u1","first_name":"نام"}';
      final rows = await BackendClient.instance
          .from('profiles')
          .update({'first_name': 'نام'})
          .eq('id', 'u1')
          .select();
      expect(adapter.requests.single.method, 'PATCH');
      expect(adapter.requests.single.path, '/client/profiles/u1');
      expect(adapter.requests.single.data['first_name'], 'نام');
      expect(rows.single['id'], 'u1');
    },
  );

  test(
    'daily food logs use the document endpoint and preserve date filters',
    () async {
      adapter.response = '[]';
      final row = await BackendClient.instance
          .from('food_logs')
          .select()
          .eq('user_id', 'u1')
          .eq('log_date', '2026-11-03')
          .maybeSingle();
      expect(row, isNull);
      expect(adapter.requests.single.path, '/client/food-logs');
      expect(adapter.requests.single.queryParameters['log_date'], '2026-11-03');
    },
  );

  test(
    'backend errors propagate instead of pretending a read or write succeeded',
    () async {
      adapter.status = 500;
      adapter.response = '{"message":"offline"}';
      await expectLater(
        BackendClient.instance.from('food_logs').select().maybeSingle(),
        throwsA(isA<DioException>()),
      );
      await expectLater(
        BackendClient.instance
            .from('food_logs')
            .update({'meals': []})
            .eq('id', 'x'),
        throwsA(isA<DioException>()),
      );
    },
  );

  test('paginated exercise results are unwrapped as rows', () async {
    adapter.response = '{"total":1,"items":[{"id":1,"name":"Squat"}]}';
    final rows = await BackendClient.instance.from('exercises').select();
    expect(rows.single['name'], 'Squat');
  });

  test('OTP login updates the in-memory session immediately', () async {
    adapter.response =
        '{"accessToken":"token-123","refreshToken":"refresh-123","isNewUser":false}';
    await OTPService.verifyOTP('+989123456789', '123456');
    expect(ApiClient.instance.accessToken, 'token-123');
    expect(adapter.requests.single.data['phone'], '09123456789');
  });

  test(
    'signup sends phone verification proof and consumes it after success',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('register_token', 'phone-proof');
      final futureExp =
          DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
              1000;
      final jwt =
          '${base64UrlEncode(utf8.encode('{"alg":"HS256"}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': 'user-new-1', 'phone': '09123456789', 'role': 'ATHLETE', 'exp': futureExp})))}.sig';
      adapter.response =
          '{"accessToken":"$jwt","refreshToken":"new-refresh"}';
      final session = await AuthService().signUpWithPhone(
        '09123456789',
        'new_user',
      );
      expect(adapter.requests.single.data['registerToken'], 'phone-proof');
      expect(prefs.getString('register_token'), isNull);
      expect(session, isNotNull);
      expect(session!.user.id, 'user-new-1');
      expect(session.isExpired, isFalse);
    },
  );

  test('security hardening: malformed tokens yield null user, expired JWT detected, untrusted APK blocked', () {
    ApiClient.instance.setToken('not-a-valid-jwt');
    expect(BackendAuth.instance.currentUser, isNull);

    final pastExp =
        DateTime.now().subtract(const Duration(minutes: 5)).millisecondsSinceEpoch ~/
            1000;
    final expiredJwt =
        '${base64UrlEncode(utf8.encode('{"alg":"HS256"}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': 'u1', 'phone': '09123456789', 'role': 'ATHLETE', 'exp': pastExp})))}.sig';
    final expiredSession = BackendSession(
      accessToken: expiredJwt,
      user: BackendUser(id: 'u1'),
    );
    expect(expiredSession.isExpired, isTrue);

    expect(ClientSecretGuard.blocksClientSmsCredentials, isTrue);
    expect(ClientSecretGuard.blocksDirectPaymentGatewayApi, isTrue);
    expect(AppConfig.zibalMerchantId, isEmpty);
    expect(AppConfig.zibalApiKey, isEmpty);
    expect(
      WebProxyUrl.resolve('https://dl.gymaipro.ir/music/track.mp3'),
      'https://dl.gymaipro.ir/music/track.mp3',
    );
    expect(ApkInstallService.isTrustedApkUri(Uri.parse('https://dl.gymaipro.ir/app.apk')), isTrue);
    expect(ApkInstallService.isTrustedApkUri(Uri.parse('http://dl.gymaipro.ir/app.apk')), isFalse);
    expect(ApkInstallService.isTrustedApkUri(Uri.parse('https://evil.example.com/app.apk')), isFalse);
  });

  test('signup without phone verification never sends a request', () async {
    await expectLater(
      AuthService().signUpWithPhone('09123456789', 'new_user'),
      throwsA(isA<BackendException>()),
    );
    expect(adapter.requests, isEmpty);
  });
}
