import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/debug/debug_test_accounts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Normal, single-use console OTP against the local development server only.
/// No fixed password, role assignment, or privileged login endpoint.
class DebugAccountLoginService {
  Future<Session> signIn(DebugTestAccount account) async {
    final api = ApiClient.instance;
    final uri = Uri.tryParse(api.dio.options.baseUrl);
    final known = DebugTestAccounts.all.any(
      (a) =>
          a.phone == account.phone &&
          a.username == account.username &&
          a.role == account.role,
    );
    if (!kDebugMode ||
        !known ||
        uri == null ||
        ![
          'localhost',
          '127.0.0.1',
          '::1',
          '[::1]',
          '10.0.2.2',
        ].contains(uri.host)) {
      throw BackendException(
        'ورود آزمایشی فقط روی سرور محلی و نسخهٔ دیباگ فعال است',
      );
    }
    final previous = api.accessToken;
    void checkCurrent() {
      if (api.accessToken != previous)
        throw BackendException('حساب هنگام درخواست تغییر کرد؛ دوباره تلاش کن');
    }

    final status = await api.get<Map<String, dynamic>>(
      '/auth/development-status',
    );
    checkCurrent();
    if (status.data?['debugAccountsEnabled'] != true) {
      throw BackendException(
        'ورود آزمایشی روی سرور محلی فعال نیست؛ اجرای بک‌اند در حالت development را بررسی کن',
      );
    }
    final exists = await api.get<Map<String, dynamic>>(
      '/auth/check-user',
      queryParameters: {'phone': account.phone},
    );
    checkCurrent();
    if (exists.data?['exists'] != true)
      throw BackendException(
        'حساب آزمایشی ساخته نشده؛ seed:debug را در بک‌اند اجرا کن',
      );
    final otp = await api.post<Map<String, dynamic>>(
      '/auth/send-otp',
      data: {'phone': account.phone},
    );
    checkCurrent();
    final code = otp.data?['devCode'];
    if (code is! String || !RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw BackendException('کد توسعه دریافت نشد؛ حساب فعلی حفظ شد');
    }
    final response = await api.post<Map<String, dynamic>>(
      '/auth/verify-otp',
      data: {'phone': account.phone, 'code': code},
    );
    checkCurrent();
    final data = response.data ?? {};
    final user = data['user'];
    final access = data['accessToken'];
    final refresh = data['refreshToken'];
    if (data['isNewUser'] == true ||
        user is! Map ||
        user['phone'] != account.phone ||
        user['username'] != account.username ||
        user['role']?.toString().toLowerCase() != account.role ||
        access is! String ||
        refresh is! String ||
        access.isEmpty ||
        refresh.isEmpty) {
      throw BackendException('هویت حساب آزمایشی تأیید نشد؛ حساب فعلی حفظ شد');
    }
    Map<String, dynamic> claims;
    try {
      final parts = access.split('.');
      if (parts.length != 3) throw const FormatException();
      claims = Map<String, dynamic>.from(
        jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))))
            as Map,
      );
    } on Object {
      throw BackendException('نشست آزمایشی معتبر دریافت نشد؛ حساب فعلی حفظ شد');
    }
    if (claims['sub'] != user['id'] ||
        claims['phone'] != account.phone ||
        claims['username'] != account.username ||
        claims['role']?.toString().toLowerCase() != account.role) {
      throw BackendException(
        'هویت نشست آزمایشی مطابقت ندارد؛ حساب فعلی حفظ شد',
      );
    }
    final prefs = await SharedPreferences.getInstance();
    checkCurrent();
    await prefs.setString('access_token', access);
    await prefs.setString('refresh_token', refresh);
    await prefs.remove('register_token');
    api.setToken(access);
    BackendAuth.instance.notifySignedIn();
    return BackendAuth.instance.currentSession!;
  }
}
