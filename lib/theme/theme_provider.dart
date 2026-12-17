import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Provider برای مدیریت تم اپلیکیشن
///
/// این کلاس از SharedPreferences برای ذخیره تنظیمات تم استفاده می‌کند
/// و به صورت پیش‌فرض از تنظیمات سیستم ([ThemeMode.system]) پیروی می‌کند.
class ThemeProvider extends ChangeNotifier {
  new() {
    unawaited(_loadTheme());
  }

  ThemeMode _themeMode = ThemeMode.system;
  static const String _themeModeKey = 'theme_mode';
  bool _isLoading = true;

  /// وضعیت بارگذاری تم
  bool get isLoading => _isLoading;

  /// حالت فعلی تم
  ThemeMode get themeMode => _themeMode;

  Brightness get _effectiveBrightness {
    switch (_themeMode) {
      case ThemeMode.dark:
        return Brightness.dark;
      case ThemeMode.light:
        return Brightness.light;
      case ThemeMode.system:
        return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
  }

  /// آیا تم تاریک فعال است؟
  ///
  /// در حالت [ThemeMode.system] روشنایی فعلی پلتفرم را بررسی می‌کند.
  bool get isDarkMode => _effectiveBrightness == Brightness.dark;

  /// تم فعلی برای استفاده در MaterialApp
  ThemeData get currentTheme =>
      isDarkMode ? AppTheme.darkTheme : AppTheme.lightTheme;

  /// بارگذاری تنظیمات تم از SharedPreferences
  Future<void> _loadTheme() async {
    try {
      _isLoading = true;
      notifyListeners();

      final prefs = await SharedPreferences.getInstance();
      final savedMode = prefs.getString(_themeModeKey);

      if (savedMode != null) {
        switch (savedMode) {
          case 'dark':
            _themeMode = ThemeMode.dark;
          case 'light':
            _themeMode = ThemeMode.light;
          case 'system':
            _themeMode = ThemeMode.system;
          default:
            _themeMode = ThemeMode.system;
        }
      } else {
        _themeMode = ThemeMode.system;
      }
    } on Object catch (e) {
      debugPrint('خطا در بارگذاری تم: $e');
      _themeMode = ThemeMode.system;
    } finally {
      _isLoading = false;
      _applySystemUiOverlay();
      notifyListeners();
    }
  }

  /// تغییر تم (toggle بین light و dark؛ در حالت system به حالت مخالف فعلی می‌رود)
  Future<void> toggleTheme() async {
    await setThemeMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);
  }

  /// تنظیم تم به صورت مستقیم (برای سازگاری با کد قدیمی)
  // ignore: avoid_positional_boolean_parameters
  Future<void> setTheme(bool isDark) async {
    await setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
  }

  /// تنظیم حالت تم
  ///
  /// [mode]: حالت تم مورد نظر (light, dark, یا system)
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;

    _themeMode = mode;
    _applySystemUiOverlay();
    notifyListeners();

    await _saveTheme();
  }

  void _applySystemUiOverlay() {
    SystemChrome.setSystemUIOverlayStyle(
      AppTheme.systemOverlayStyleFor(_effectiveBrightness),
    );
  }

  /// ذخیره تنظیمات تم در SharedPreferences
  Future<void> _saveTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final modeString = switch (_themeMode) {
        ThemeMode.dark => 'dark',
        ThemeMode.light => 'light',
        ThemeMode.system => 'system',
      };
      await prefs.setString(_themeModeKey, modeString);
    } on Object catch (e) {
      debugPrint('خطا در ذخیره تم: $e');
    }
  }
}
