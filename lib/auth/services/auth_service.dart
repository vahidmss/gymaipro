import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Clean NestJS-powered Auth & User Service.
class AuthService {
  static BackendClient get client => BackendClient.instance;

  String normalizePhoneNumber(String phoneNumber) {
    return PhoneUtils.normalize(phoneNumber);
  }

  /// Check username uniqueness via NestJS API
  Future<bool> isUsernameUnique(String username) async {
    try {
      final res = await ApiClient.instance.get<Map<String, dynamic>>(
        '/auth/check-username',
        queryParameters: {'username': username},
      );
      if (res.statusCode == 200 && res.data != null) {
        return res.data!['isUnique'] == true;
      }
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('isUsernameUnique error: $e');
      return false;
    }
  }

  /// Check if user exists via NestJS API
  Future<bool> doesUserExist(String phoneNumber) async {
    try {
      final normalized = normalizePhoneNumber(phoneNumber);
      final res = await ApiClient.instance.get<Map<String, dynamic>>(
        '/auth/check-user',
        queryParameters: {'phone': normalized},
      );
      if (res.statusCode == 200 && res.data != null) {
        return res.data!['exists'] == true;
      }
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('doesUserExist error: $e');
      return false;
    }
  }

  /// Register user with phone number and username
  Future<Session?> signUpWithPhone(String phoneNumber, String username) async {
    try {
      final normalized = normalizePhoneNumber(phoneNumber);
      final prefs = await SharedPreferences.getInstance();
      final registerToken = prefs.getString('register_token');
      if (registerToken == null || registerToken.isEmpty) {
        throw BackendException('ابتدا شماره تلفن را با کد پیامکی تایید کنید');
      }
      final res = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'phone': normalized,
          'username': username,
          'registerToken': registerToken,
        },
      );

      if (res.statusCode == 200 || res.statusCode == 201) {
        final data = res.data ?? {};
        final prefs = await SharedPreferences.getInstance();
        final accessToken = data['accessToken']?.toString();
        final refreshToken = data['refreshToken']?.toString();
        if (accessToken != null) {
          await prefs.setString('access_token', accessToken);
          ApiClient.instance.setToken(accessToken);
        }
        if (refreshToken != null) {
          await prefs.setString('refresh_token', refreshToken);
        }
        await prefs.remove('register_token');
        BackendAuth.instance.notifySignedIn();

        return BackendAuth.instance.currentSession;
      }
      return null;
    } catch (e) {
      if (kDebugMode) debugPrint('signUpWithPhone error: $e');
      rethrow;
    }
  }

  /// Sign in with phone number
  Future<Session?> signInWithPhone(String phoneNumber) async {
    return BackendAuth.instance.currentSession;
  }

  /// Sign out
  Future<void> signOut() async {
    await BackendAuth.instance.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_profile_cache');
  }

  /// Get current user profile
  Future<UserProfile?> getCurrentUserProfile() async {
    try {
      final res = await ApiClient.instance.get<Map<String, dynamic>>(
        '/users/me',
      );
      if (res.statusCode == 200 && res.data != null) {
        final userData = res.data!;
        final profileData = userData['profile'] is Map
            ? userData['profile'] as Map
            : {};
        return UserProfile.fromJson({
          'id': userData['id']?.toString() ?? '',
          'username': userData['username']?.toString() ?? '',
          'phone_number': userData['phone']?.toString(),
          'role': userData['role']?.toString().toLowerCase() ?? 'athlete',
          'gender': profileData['gender']?.toString().toLowerCase(),
          'height': profileData['height'],
          'weight': profileData['weight'],
          'avatar_url': profileData['avatarUrl'],
          'bio': profileData['bio'],
        });
      }
    } catch (e) {
      if (kDebugMode) debugPrint('getCurrentUserProfile error: $e');
    }
    return null;
  }

  /// Get profile by phone number
  Future<UserProfile?> getProfileByPhone(String phoneNumber) async {
    return getCurrentUserProfile();
  }

  /// Ensure profile exists
  Future<bool> ensureProfileExists(
    String userId, {
    String? username,
    String? phoneNumber,
  }) async {
    return true;
  }

  /// Upload profile image bytes to NestJS backend storage
  Future<String?> uploadProfileImageBytes(
    dynamic arg1,
    dynamic arg2, {
    String? extension,
    String? mimeType,
  }) async {
    try {
      Uint8List bytes;
      String filename = 'avatar.jpg';
      if (arg1 is Uint8List) {
        bytes = arg1;
        if (arg2 is String) filename = arg2;
      } else {
        if (arg2 is Uint8List) {
          bytes = arg2;
        } else {
          return null;
        }
        filename = 'avatar_${arg1}.${extension ?? "jpg"}';
      }

      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      final res = await ApiClient.instance.post<Map<String, dynamic>>(
        '/storage/upload',
        data: formData,
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        return res.data?['url']?.toString();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('uploadProfileImageBytes error: $e');
    }
    return null;
  }

  Future<void> testDatabaseConnection({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final res = await ApiClient.instance.get(
      '/auth/check-username?username=healthprobe',
    );
    if (res.statusCode != 200) {
      throw Exception('Server unreachable');
    }
  }
}
