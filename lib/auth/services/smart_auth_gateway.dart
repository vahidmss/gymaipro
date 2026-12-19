import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gymaipro/auth/services/auth_service.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/app_api_bridge.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Result of requesting an SMS OTP code.
@immutable
class SendOtpOutcome {
  const new({
    required this.success,
    this.errorMessage,
    this.resendCooldownSeconds = 60,
  });

  final bool success;
  final String? errorMessage;
  final int resendCooldownSeconds;
}

/// Result of verifying a 6-digit SMS OTP code against `/api/auth/verify-otp`.
@immutable
class VerifyOtpOutcome {
  const new({
    required this.success,
    this.isNewUser = false,
    this.needsUsernameSetup = false,
    this.errorMessage,
  });

  final bool success;
  final bool isNewUser;
  final bool needsUsernameSetup;
  final String? errorMessage;
}

/// Abstract gateway isolating auth network & session calls for smart auth.
abstract class SmartAuthGateway {
  const new();

  Future<SendOtpOutcome> sendOtp(String normalizedPhone);

  Future<VerifyOtpOutcome> verifyOtp(String normalizedPhone, String code);

  Future<bool> finalizeExistingUserSignIn(String normalizedPhone);

  Future<bool> checkUsernameUnique(String username);
}

/// Production gateway talking directly to GymAI Pro's NestJS auth endpoints.
///
/// Calls `POST /auth/send-otp` directly without a pre-OTP `check-user` probe,
/// avoiding account enumeration and cutting one round-trip on mobile networks.
class DefaultSmartAuthGateway extends SmartAuthGateway {
  const new();

  @override
  Future<SendOtpOutcome> sendOtp(String normalizedPhone) async {
    final phone = PhoneUtils.normalize(normalizedPhone);
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/send-otp',
        data: <String, dynamic>{'phone': phone},
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        if (kDebugMode) {
          debugPrint('✅ SmartAuth OTP sent: $data');
        }
        return const SendOtpOutcome(success: true);
      }
      return const SendOtpOutcome(
        success: false,
        errorMessage: 'ارسال کد تایید انجام نشد؛ لطفاً دوباره تلاش کنید.',
      );
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('SmartAuth sendOtp error: $e');
      }
      return SendOtpOutcome(
        success: false,
        errorMessage: GymErrorCopy.from(
          e,
          fallback: 'خطا در ارسال کد تایید؛ لطفاً دوباره تلاش کنید.',
        ),
      );
    }
  }

  @override
  Future<VerifyOtpOutcome> verifyOtp(
    String normalizedPhone,
    String code,
  ) async {
    final phone = PhoneUtils.normalize(normalizedPhone);
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/verify-otp',
        data: <String, dynamic>{
          'phone': phone,
          'code': code.trim(),
        },
      );

      if (response.statusCode != 200 && response.statusCode != 201) {
        return const VerifyOtpOutcome(
          success: false,
          errorMessage: 'کد وارد شده صحیح نیست.',
        );
      }

      final data = response.data;
      if (data == null) {
        return const VerifyOtpOutcome(
          success: false,
          errorMessage: 'پاسخ معتبری از سرور دریافت نشد.',
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final accessToken = data['accessToken'] as String?;
      final refreshToken = data['refreshToken'] as String?;
      final registerToken = data['registerToken'] as String?;

      if (accessToken != null && accessToken.isNotEmpty) {
        await prefs.setString('access_token', accessToken);
        ApiClient.instance.setToken(accessToken);
        await prefs.remove('register_token');
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await prefs.setString('refresh_token', refreshToken);
        }
        BackendAuth.instance.notifySignedIn();
      } else if (registerToken != null && registerToken.isNotEmpty) {
        await prefs.remove('access_token');
        await prefs.remove('refresh_token');
        ApiClient.instance.setToken(null);
        await prefs.setString('register_token', registerToken);
      }

      final isNewUser =
          (data['isNewUser'] as bool? ?? false) ||
          (registerToken != null && registerToken.isNotEmpty);

      final user = data['user'];
      var needsUsernameSetup = false;
      if (!isNewUser && user is Map<String, dynamic>) {
        final existingUsername = (user['username'] as String? ?? '').trim();
        if (existingUsername.isEmpty || existingUsername.startsWith('user_')) {
          needsUsernameSetup = true;
        }
      }

      return VerifyOtpOutcome(
        success: true,
        isNewUser: isNewUser,
        needsUsernameSetup: needsUsernameSetup,
      );
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('SmartAuth verifyOtp error: $e');
      }
      return VerifyOtpOutcome(
        success: false,
        errorMessage: GymErrorCopy.from(
          e,
          fallback: 'کد وارد شده صحیح نیست یا منقضی شده است.',
        ),
      );
    }
  }

  @override
  Future<bool> finalizeExistingUserSignIn(String normalizedPhone) async {
    final authService = AuthService();
    final phone = authService.normalizePhoneNumber(normalizedPhone);
    final session = await authService.signInWithPhone(phone);
    if (session == null) return false;

    try {
      await AuthStateService().saveAuthState(session, phoneNumber: phone);
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('SmartAuth saveAuthState error: $e');
      }
    }
    return true;
  }

  @override
  Future<bool> checkUsernameUnique(String username) {
    return AuthService()
        .isUsernameUnique(username)
        .timeout(
          const Duration(seconds: 8),
          onTimeout: () => throw TimeoutException('Username uniqueness check'),
        );
  }
}
