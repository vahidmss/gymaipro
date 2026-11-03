import 'dart:async';

import 'package:gymaipro/core/backend_client.dart';

class AuthHelper {
  /// فقط کاربر واقعی GymBackend؛ اگر نباشد null
  static String? get currentUserIdSync {
    return GymBackend.instance.client.auth.currentUser?.id;
  }

  static Future<String?> getCurrentUserId() async {
    return GymBackend.instance.client.auth.currentUser?.id;
  }

  static bool get isLoggedInSync {
    return GymBackend.instance.client.auth.currentUser != null;
  }

  static Future<bool> isUserLoggedIn() async {
    return GymBackend.instance.client.auth.currentUser != null;
  }

  static User? getRealUser() {
    return GymBackend.instance.client.auth.currentUser;
  }

  /// لیسن به تغییرات وضعیت احراز هویت (لاگین/لاگ‌اوت/ریفِرش)
  static StreamSubscription<AuthState> onAuthChange(
    void Function(AuthState state) handler,
  ) {
    return GymBackend.instance.client.auth.onAuthStateChange.listen((data) {
      handler(data);
    });
  }
}
