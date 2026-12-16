import 'package:flutter/foundation.dart';
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/auth/utils/phone_utils.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/debug/debug_test_accounts.dart';
import 'package:gymaipro/debug/debug_account_login_service.dart';
import 'package:gymaipro/navigation/screens/main_navigation_screen.dart';
import 'package:gymaipro/services/logout_cache_clear_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gymaipro/core/backend_client.dart';

/// Switches the live GymBackend session to a seeded debug test account.
///
/// Only callable when [kDebugMode] is true.
///
/// Critical: does **not** call [enterMainAppAfterAuth] / rebuild `/main`.
/// Recreating the main shell after a heavy cache clear was causing ANRs.
class DebugAccountSwitchService {
  DebugAccountSwitchService({AuthStateService? authStateService})
    : _authStateService = authStateService ?? AuthStateService();

  final AuthStateService _authStateService;
  static bool _switchInProgress = false;

  Future<void> switchTo(DebugTestAccount account) async {
    if (_switchInProgress)
      throw BackendException('تعویض حساب در حال انجام است؛ کمی صبر کن');
    _switchInProgress = true;
    try {
      await _performSwitch(account);
    } finally {
      _switchInProgress = false;
    }
  }

  Future<void> _performSwitch(DebugTestAccount account) async {
    assert(kDebugMode, 'DebugAccountSwitchService is debug-only');
    if (!kDebugMode) {
      throw StateError('Account switcher is only available in debug mode');
    }

    final targetPhone = PhoneUtils.normalize(account.phone);
    final previousUserId = GymBackend.instance.client.auth.currentUser?.id;

    if (kDebugMode) {
      debugPrint(
        'DEBUG switch v3: → ${account.username} ($targetPhone) '
        'from=$previousUserId',
      );
    }

    if (_isAlreadyOnAccount(account)) {
      if (kDebugMode) {
        debugPrint('DEBUG switch v3: already on target — soft reload only');
      }
      SimpleProfileService.invalidateCache();
      await _reloadUi();
      return;
    }

    // 1) Replace session in place (no explicit signOut — GoTrue may still emit
    //    a brief signedOut while swapping users; we avoid a full /main rebuild).
    final session = await DebugAccountLoginService().signIn(account);

    // 2) Clear previous user's local caches once, then mark new id so
    //    saveAuthState does not clear again.
    await LogoutCacheClearService.clearAllUserData(
      previousUserId: previousUserId,
    );
    SimpleProfileService.invalidateCache();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_logged_in_user_id', session.user.id);
    } catch (_) {}

    await _authStateService.saveAuthState(session, phoneNumber: targetPhone);
    SimpleProfileService.invalidateCache();

    if (kDebugMode) {
      debugPrint(
        'DEBUG switch v3: session ok user=${session.user.id} — soft reload',
      );
    }

    // 3) Soft reload shell tabs (no pushNamedAndRemoveUntil).
    await _reloadUi();
  }

  bool _isAlreadyOnAccount(DebugTestAccount account) {
    final user = GymBackend.instance.client.auth.currentUser;
    return user != null &&
        PhoneUtils.normalize(user.phone ?? '') == account.phone &&
        user.role.toLowerCase() == account.role;
  }

  Future<void> _reloadUi() async {
    popRootNavigatorOverlays();
    final reloaded = await MainNavigationScreen.reloadAfterAccountSwitch();
    if (reloaded) return;

    // Shell not mounted (rare) — last resort.
    if (kDebugMode) {
      debugPrint('DEBUG switch v3: shell inactive — enterMainAppAfterAuth');
    }
    enterMainAppAfterAuth();
  }
}
