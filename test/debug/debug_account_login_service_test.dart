import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/debug/debug_account_login_service.dart';
import 'package:gymaipro/debug/debug_test_accounts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);
  final Future<ResponseBody> Function(RequestOptions) respond;
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? body,
    Future<void>? cancel,
  ) => respond(o);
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
String _token(
  String id, {
  String phone = 'original',
  String username = 'original',
  String role = 'ATHLETE',
}) =>
    '${base64UrlEncode(utf8.encode('{}'))}.${base64UrlEncode(utf8.encode(jsonEncode({'sub': id, 'phone': phone, 'username': username, 'role': role})))}.fixture';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late String original;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    original = _token('original');
    await prefs.setString('access_token', original);
    await prefs.setString('refresh_token', 'original-refresh');
    ApiClient.instance.init(baseUrl: 'http://localhost/api');
    await Future<void>.delayed(Duration.zero);
    ApiClient.instance.setToken(original);
  });
  tearDown(() => ApiClient.instance.setToken(null));
  Map<String, dynamic> result(DebugTestAccount a) => {
    'isNewUser': false,
    'accessToken': _token(
      a.username,
      phone: a.phone,
      username: a.username,
      role: a.role.toUpperCase(),
    ),
    'refreshToken': 'fixture-refresh',
    'user': {
      'id': a.username,
      'phone': a.phone,
      'username': a.username,
      'role': a.role.toUpperCase(),
    },
  };

  for (final account in [
    DebugTestAccounts.athlete,
    DebugTestAccounts.trainer,
    DebugTestAccounts.admin,
  ]) {
    test(
      '${account.role} uses console OTP and adopts only the validated session',
      () async {
        final paths = <String>[];
        ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
          paths.add(o.path);
          if (o.path.endsWith('development-status'))
            return _json({'debugAccountsEnabled': true});
          if (o.path.endsWith('check-user')) return _json({'exists': true});
          if (o.path.endsWith('send-otp')) return _json({'devCode': '123456'});
          expect(o.path, '/auth/verify-otp');
          expect(o.data, {'phone': account.phone, 'code': '123456'});
          return _json(result(account));
        });
        final session = await DebugAccountLoginService().signIn(account);
        expect(session.user.phone, account.phone);
        expect(session.user.role.toLowerCase(), account.role);
        expect(paths, [
          '/auth/development-status',
          '/auth/check-user',
          '/auth/send-otp',
          '/auth/verify-otp',
        ]);
        expect(prefs.getString('refresh_token'), 'fixture-refresh');
      },
    );
  }
  for (final mode in [
    'disabled',
    'missing',
    'no-code',
    'wrong-role',
    'failed-verification',
    'wrong-claims',
  ]) {
    test(
      '$mode preserves original session and never falls back to a fixed password',
      () async {
        final paths = <String>[];
        ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
          paths.add(o.path);
          if (o.path.endsWith('development-status'))
            return _json({'debugAccountsEnabled': mode != 'disabled'});
          if (o.path.endsWith('check-user'))
            return _json({'exists': mode != 'missing'});
          if (o.path.endsWith('send-otp'))
            return _json(
              mode == 'no-code' ? <String, dynamic>{} : {'devCode': '123456'},
            );
          if (mode == 'failed-verification')
            return _json({'message': 'کد نامعتبر است'}, 400);
          final data = result(DebugTestAccounts.athlete);
          if (mode == 'wrong-role')
            (data['user'] as Map<String, dynamic>)['role'] = 'ADMIN';
          if (mode == 'wrong-claims')
            data['accessToken'] = _token('somebody-else');
          return _json(data);
        });
        await expectLater(
          DebugAccountLoginService().signIn(DebugTestAccounts.athlete),
          throwsA(isA<Object>()),
        );
        expect(ApiClient.instance.accessToken, original);
        expect(prefs.getString('access_token'), original);
        expect(prefs.getString('refresh_token'), 'original-refresh');
        if (mode == 'disabled' || mode == 'missing')
          expect(paths, isNot(contains('/auth/send-otp')));
      },
    );
  }
  test('remote API cannot request OTP or impersonate debug accounts', () async {
    ApiClient.instance.dio.options.baseUrl = 'https://example.com/api';
    var requested = false;
    ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
      requested = true;
      return _json({});
    });
    await expectLater(
      DebugAccountLoginService().signIn(DebugTestAccounts.admin),
      throwsA(isA<BackendException>()),
    );
    expect(requested, isFalse);
  });
}
