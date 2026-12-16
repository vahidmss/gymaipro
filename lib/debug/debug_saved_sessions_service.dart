import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/services/logout_cache_clear_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A real authenticated session saved locally in debug builds so testers can
/// switch between multiple accounts on a standalone phone (no USB / localhost)
/// without weakening production authentication.
class DebugSavedSession {
  const DebugSavedSession({
    required this.userId,
    required this.phone,
    required this.username,
    required this.role,
    required this.displayName,
    required this.accessToken,
    required this.refreshToken,
    required this.savedAtIso,
  });

  factory DebugSavedSession.fromJson(Map<String, dynamic> json) {
    return DebugSavedSession(
      userId: json['userId']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      role: json['role']?.toString() ?? 'athlete',
      displayName: json['displayName']?.toString() ?? '',
      accessToken: json['accessToken']?.toString() ?? '',
      refreshToken: json['refreshToken']?.toString() ?? '',
      savedAtIso: json['savedAtIso']?.toString() ?? '',
    );
  }

  final String userId;
  final String phone;
  final String username;
  final String role;
  final String displayName;
  final String accessToken;
  final String refreshToken;
  final String savedAtIso;

  String get titleFa {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    return phone;
  }

  String get roleFa {
    switch (role.toLowerCase()) {
      case 'admin':
        return 'ادمین';
      case 'trainer':
        return 'مربی';
      default:
        return 'ورزشکار';
    }
  }

  DebugSavedSession copyWith({
    String? accessToken,
    String? refreshToken,
    String? displayName,
    String? username,
    String? role,
    String? savedAtIso,
  }) {
    return DebugSavedSession(
      userId: userId,
      phone: phone,
      username: username ?? this.username,
      role: role ?? this.role,
      displayName: displayName ?? this.displayName,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      savedAtIso: savedAtIso ?? this.savedAtIso,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'userId': userId,
    'phone': phone,
    'username': username,
    'role': role,
    'displayName': displayName,
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'savedAtIso': savedAtIso,
  };
}

/// Debug-only multi-session vault for instant switching between real OTP-verified
/// accounts on a standalone phone connected directly to `api.gymaipro.ir`.
class DebugSavedSessionsService {
  DebugSavedSessionsService({AuthStateService? authStateService})
    : _authStateService = authStateService ?? AuthStateService();

  static const String _storageKey = 'debug_saved_sessions_v1';
  static bool _switchInProgress = false;

  final AuthStateService _authStateService;

  bool get isLocalServer {
    final uri = Uri.tryParse(ApiClient.instance.dio.options.baseUrl);
    if (uri == null) return false;
    return const <String>[
      'localhost',
      '127.0.0.1',
      '::1',
      '[::1]',
      '10.0.2.2',
    ].contains(uri.host);
  }

  /// Captures the currently signed-in account's latest access + refresh tokens.
  Future<void> captureCurrentSession() async {
    if (!kDebugMode) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final access = prefs.getString('access_token') ?? '';
      final refresh = prefs.getString('refresh_token') ?? '';
      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null || access.isEmpty || refresh.isEmpty) return;

      final phone = PhoneUtils.normalize(
        user.phone ?? prefs.getString('last_logged_in_phone_number') ?? '',
      );
      final meta = user.userMetadata;
      final username = (meta['username'] ?? '').toString().trim();
      final displayName =
          (meta['display_name'] ??
                  meta['first_name'] ??
                  meta['full_name'] ??
                  username)
              .toString()
              .trim();

      final entry = DebugSavedSession(
        userId: user.id,
        phone: phone,
        username: username,
        role: user.role.toLowerCase(),
        displayName: displayName,
        accessToken: access,
        refreshToken: refresh,
        savedAtIso: DateTime.now().toIso8601String(),
      );
      await _upsertSession(entry);
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('DebugSavedSessionsService.captureCurrentSession: $e');
      }
    }
  }

  Future<List<DebugSavedSession>> listSessions() async {
    if (!kDebugMode) return const <DebugSavedSession>[];
    await captureCurrentSession();
    final list = await _readAll();
    final currentId = GymBackend.instance.client.auth.currentUser?.id;
    list.sort((a, b) {
      if (a.userId == currentId) return -1;
      if (b.userId == currentId) return 1;
      return b.savedAtIso.compareTo(a.savedAtIso);
    });
    return list;
  }

  Future<void> removeSession(String userId) async {
    if (!kDebugMode) return;
    final list = await _readAll();
    list.removeWhere((item) => item.userId == userId);
    await _writeAll(list);
  }

  /// Sends a real SMS OTP to [rawPhone] to add an existing account to the switcher.
  Future<void> sendOtpForAccount(String rawPhone) async {
    assert(kDebugMode, 'DebugSavedSessionsService is debug-only');
    if (!kDebugMode) return;
    final phone = PhoneUtils.normalize(rawPhone);
    if (!RegExp(r'^09[0-9]{9}$').hasMatch(phone)) {
      throw BackendException('شماره موبایل معتبر نیست (مثال: 09123456789)');
    }
    final exists = await ApiClient.instance.get<Map<String, dynamic>>(
      '/auth/check-user',
      queryParameters: <String, dynamic>{'phone': phone},
    );
    if (exists.data?['exists'] != true) {
      throw BackendException(
        'این شماره هنوز در جیم‌آی ثبت‌نام نکرده است. ابتدا یک‌بار از صفحه ورود ثبت‌نام کن.',
      );
    }
    await ApiClient.instance.post<Map<String, dynamic>>(
      '/auth/send-otp',
      data: <String, dynamic>{'phone': phone},
    );
  }

  /// Verifies real OTP, saves both the previous and newly verified accounts,
  /// and immediately switches the live app to the newly added account.
  Future<void> verifyAndSwitchNewAccount({
    required String rawPhone,
    required String code,
  }) async {
    assert(kDebugMode, 'DebugSavedSessionsService is debug-only');
    if (!kDebugMode) return;
    if (_switchInProgress) {
      throw BackendException('تعویض حساب در حال انجام است؛ کمی صبر کن');
    }
    _switchInProgress = true;
    try {
      await captureCurrentSession();
      final phone = PhoneUtils.normalize(rawPhone);
      final trimmedCode = code.trim();
      if (!RegExp(r'^[0-9]{4,8}$').hasMatch(trimmedCode)) {
        throw BackendException('کد پیامکی معتبر نیست');
      }

      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/verify-otp',
        data: <String, dynamic>{'phone': phone, 'code': trimmedCode},
      );
      final data = response.data ?? const <String, dynamic>{};
      final access = data['accessToken']?.toString() ?? '';
      final refresh = data['refreshToken']?.toString() ?? '';
      final userMap = data['user'];
      if (data['isNewUser'] == true ||
          userMap is! Map ||
          access.isEmpty ||
          refresh.isEmpty) {
        throw BackendException(
          'ورود با این شماره تکمیل نشد؛ مطمئن شو حساب ثبت‌نام شده است.',
        );
      }

      final profileMap = userMap['profile'] is Map
          ? Map<String, dynamic>.from(userMap['profile'] as Map)
          : const <String, dynamic>{};
      final entry = DebugSavedSession(
        userId: userMap['id']?.toString() ?? '',
        phone: PhoneUtils.normalize(userMap['phone']?.toString() ?? phone),
        username: userMap['username']?.toString() ?? '',
        role: (userMap['role']?.toString() ?? 'athlete').toLowerCase(),
        displayName:
            (profileMap['displayName'] ??
                    profileMap['display_name'] ??
                    userMap['username'] ??
                    '')
                .toString()
                .trim(),
        accessToken: access,
        refreshToken: refresh,
        savedAtIso: DateTime.now().toIso8601String(),
      );
      await _upsertSession(entry);
      await _applySessionAndReload(entry);
    } finally {
      _switchInProgress = false;
    }
  }

  /// Switches immediately to a previously saved real account, auto-refreshing
  /// its JWT if expired and updating the rotated refresh token atomically.
  Future<void> switchToSaved(DebugSavedSession target) async {
    assert(kDebugMode, 'DebugSavedSessionsService is debug-only');
    if (!kDebugMode) return;
    if (_switchInProgress) {
      throw BackendException('تعویض حساب در حال انجام است؛ کمی صبر کن');
    }
    _switchInProgress = true;
    try {
      await captureCurrentSession();
      final currentId = GymBackend.instance.client.auth.currentUser?.id;
      if (currentId == target.userId) {
        SimpleProfileService.invalidateCache();
        await _reloadUi();
        return;
      }

      var resolved = target;
      if (_needsRefresh(target.accessToken)) {
        final refreshed = await _refreshSavedTokens(target);
        resolved = target.copyWith(
          accessToken: refreshed.$1,
          refreshToken: refreshed.$2,
          savedAtIso: DateTime.now().toIso8601String(),
        );
        await _upsertSession(resolved);
      }

      await _applySessionAndReload(resolved);
    } finally {
      _switchInProgress = false;
    }
  }

  Future<(String, String)> _refreshSavedTokens(DebugSavedSession target) async {
    try {
      final response = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: <String, dynamic>{'refreshToken': target.refreshToken},
      );
      final data = response.data ?? const <String, dynamic>{};
      final access = data['accessToken']?.toString() ?? '';
      final refresh = data['refreshToken']?.toString() ?? '';
      if (access.isEmpty || refresh.isEmpty) {
        throw BackendException('توکن جدید از سرور دریافت نشد');
      }
      return (access, refresh);
    } on Object {
      throw BackendException(
        'نشست «${target.titleFa}» منقضی شده؛ یک‌بار با «افزودن اکانت با OTP» دوباره واردش کن.',
      );
    }
  }

  Future<void> _applySessionAndReload(DebugSavedSession entry) async {
    final previousUserId = GymBackend.instance.client.auth.currentUser?.id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('access_token', entry.accessToken);
    await prefs.setString('refresh_token', entry.refreshToken);
    await prefs.remove('register_token');
    ApiClient.instance.setToken(entry.accessToken);
    BackendAuth.instance.notifySignedIn();

    final session = BackendAuth.instance.currentSession;
    if (session == null) {
      throw BackendException('نشست انتخاب‌شده معتبر نیست');
    }

    await LogoutCacheClearService.clearAllUserData(
      previousUserId: previousUserId,
    );
    SimpleProfileService.invalidateCache();

    try {
      await prefs.setString('last_logged_in_user_id', session.user.id);
    } on Object {}

    await _authStateService.saveAuthState(session, phoneNumber: entry.phone);
    SimpleProfileService.invalidateCache();
    await _reloadUi();
  }

  bool _needsRefresh(String jwt) {
    try {
      final parts = jwt.split('.');
      if (parts.length != 3) return true;
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      if (payload is! Map) return true;
      final exp = (payload['exp'] as num?)?.toInt();
      if (exp == null) return true;
      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      return exp <= nowSec + 90;
    } on Object {
      return true;
    }
  }

  Future<void> _reloadUi() async {
    popRootNavigatorOverlays();
    final reloaded = await MainNavigationScreen.reloadAfterAccountSwitch();
    if (reloaded) return;
    enterMainAppAfterAuth();
  }

  Future<List<DebugSavedSession>> _readAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return <DebugSavedSession>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <DebugSavedSession>[];
      return decoded
          .whereType<Map>()
          .map((item) => DebugSavedSession.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.userId.isNotEmpty && item.refreshToken.isNotEmpty)
          .toList();
    } on Object {
      return <DebugSavedSession>[];
    }
  }

  Future<void> _upsertSession(DebugSavedSession entry) async {
    final list = await _readAll();
    list.removeWhere((item) => item.userId == entry.userId);
    list.insert(0, entry);
    await _writeAll(list);
  }

  Future<void> _writeAll(List<DebugSavedSession> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(list.map((item) => item.toJson()).toList(growable: false)),
    );
  }
}
