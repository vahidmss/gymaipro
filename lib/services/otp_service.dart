import 'package:flutter/foundation.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/app_api_bridge.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OTPService {
  static String normalizePhoneNumber(String phoneNumber) {
    return PhoneUtils.normalize(phoneNumber);
  }

  /// ارسال OTP از سرور نست‌جی‌اس
  static Future<bool> sendOTP(String phoneNumber) async {
    try {
      final normalizedPhone = normalizePhoneNumber(phoneNumber);
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/send-otp',
        data: {'phone': normalizedPhone},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (kDebugMode) {
          debugPrint('✅ OTP sent successfully: ${response.data}');
        }
        return true;
      }
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('Error sending OTP: $e');
      return false;
    }
  }

  /// اعتبارسنجی کد OTP در سرور نست‌جی‌اس
  static Future<Map<String, dynamic>?> verifyOTP(
    String phoneNumber,
    String code,
  ) async {
    try {
      final normalizedPhone = normalizePhoneNumber(phoneNumber);
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/verify-otp',
        data: {'phone': normalizedPhone, 'code': code.trim()},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data as Map<String, dynamic>;
        final prefs = await SharedPreferences.getInstance();

        if (data['accessToken'] != null) {
          await prefs.setString('access_token', data['accessToken'] as String);
          ApiClient.instance.setToken(data['accessToken'] as String);
          await prefs.remove('register_token');
          BackendAuth.instance.notifySignedIn();
        }
        if (data['refreshToken'] != null) {
          await prefs.setString(
            'refresh_token',
            data['refreshToken'] as String,
          );
        }
        if (data['registerToken'] != null) {
          // Registration proof is not an authenticated user session.
          await prefs.remove('access_token');
          await prefs.remove('refresh_token');
          ApiClient.instance.setToken(null);
          await prefs.setString(
            'register_token',
            data['registerToken'] as String,
          );
        }

        return data;
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('Error verifying OTP: $e');
      return null;
    }
  }
}
