// Positional `isDark` boolean parameters are preserved for backward compatibility
// with existing trainer channel callers.
// ignore_for_file: avoid_positional_boolean_parameters

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_shadows.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// رنگ‌ها و پس‌زمینه کانال مربی — هماهنگ با [GymTokens].
class TrainerChannelTheme {
  new _();

  static GymTokens _tokens(bool isDark) =>
      isDark ? GymTokens.dark : GymTokens.light;

  // ─── scaffold / appbar ───────────────────────────────────
  static Color scaffoldBackground(bool isDark) => _tokens(isDark).bg;

  static Color appBarBackground(bool isDark) => _tokens(isDark).chrome;

  // ─── حباب ────────────────────────────────────────────────
  static Color bubbleColor(bool isDark) => _tokens(isDark).surface;

  static List<BoxShadow> bubbleShadow(bool isDark) =>
      isDark ? const <BoxShadow>[] : GymShadows.small;

  // ─── نوار ارسال ─────────────────────────────────────────
  static Color composeBarBackground(bool isDark) => _tokens(isDark).chrome;

  static Color composeFieldBackground(bool isDark) {
    final t = _tokens(isDark);
    return isDark ? t.surfaceElevated : t.neutralFill;
  }

  // ─── chip تاریخ ─────────────────────────────────────────
  static Color dateChipBackground(bool isDark) => _tokens(isDark).neutralFill;

  // ─── پس‌زمینه تمیز بدون الگوی تلگرامی ─────────────────────
  static Widget wallpaper({required bool isDark, required Widget child}) {
    return ColoredBox(
      color: scaffoldBackground(isDark),
      child: child,
    );
  }

  // ─── گوشه‌های حباب (دم پایین راست) ─────────────────────
  static BorderRadius channelBubbleRadius({
    bool isFirst = true,
    bool isLast = true,
  }) {
    const r = 14.0;
    const inner = 6.0;
    return BorderRadius.only(
      topRight: Radius.circular(isFirst ? r : inner),
      topLeft: const Radius.circular(r),
      bottomLeft: const Radius.circular(r),
      bottomRight: Radius.circular(isLast ? 4.0 : inner),
    );
  }
}
