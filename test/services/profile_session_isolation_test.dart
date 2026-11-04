import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileAdapter implements HttpClientAdapter {
  final started = Completer<void>();
  final releaseFirst = Completer<void>();
  bool holdFirst = false;
  int calls = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    final id = options.queryParameters['auth_user_id'];
    if (holdFirst && id == 'a') {
      if (!started.isCompleted) started.complete();
      await releaseFirst.future;
    }
    return ResponseBody.fromString(
      jsonEncode([
        {
          'id': id,
          'auth_user_id': id,
          'username': 'user_$id',
          'role': 'athlete',
        },
      ]),
      200,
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
  late ProfileAdapter adapter;
  Future<void> login(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = base64Url.encode(
      utf8.encode(jsonEncode({'sub': id, 'role': 'ATHLETE'})),
    );
    final token = id == null ? null : 'header.$payload.signature';
    if (token == null) {
      await prefs.remove('access_token');
    } else {
      await prefs.setString('access_token', token);
    }
    ApiClient.instance.setToken(token);
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    ApiClient.instance.init(baseUrl: 'http://localhost:3001/api');
    adapter = ProfileAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
    SimpleProfileService.invalidateCache();
    await Future<void>.delayed(Duration.zero);
    await login('a');
  });
  test('cached profile and role never cross account boundaries', () async {
    expect((await SimpleProfileService.getCurrentProfile())?['id'], 'a');
    await login('b');
    expect(SimpleProfileService.peekCachedProfile(), isNull);
    expect(SimpleProfileService.cachedRole, isNull);
    expect((await SimpleProfileService.getCurrentProfile())?['id'], 'b');
    await login(null);
    expect(await SimpleProfileService.getCurrentProfile(), isNull);
    expect(SimpleProfileService.peekCachedProfile(), isNull);
  });
  test(
    'late request from the previous account cannot replace the current profile',
    () async {
      adapter.holdFirst = true;
      final oldRequest = SimpleProfileService.getCurrentProfile();
      await adapter.started.future;
      await login('b');
      expect((await SimpleProfileService.getCurrentProfile())?['id'], 'b');
      adapter.releaseFirst.complete();
      expect(await oldRequest, isNull);
      expect(SimpleProfileService.peekCachedProfile()?['id'], 'b');
    },
  );
}
