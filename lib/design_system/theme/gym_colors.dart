import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// GymAI dark-mode compile-time color tokens mirroring [GymTokens.dark].
/// Prefer [GymTokens.of] / `context.tokens` in light/dark-aware widgets.
abstract final class GymColors {
  // Brand (Championship Gold — mirrors GymTokens.dark)
  static const Color primary = Color(0xFFF2B738);
  static const Color primaryDark = Color(0xFF8C5A00);
  static const Color onPrimary = Color(0xFF0A0906);

  // Surfaces (Iron Obsidian — mirrors GymTokens.dark)
  static const Color background = Color(0xFF08090B);
  static const Color surface = Color(0xFF121418);
  static const Color card = Color(0xFF121418);
  static const Color elevated = Color(0xFF1A1D24);
  static const Color overlay = Color(0xFF181B22);

  // Semantic (mirrors GymTokens.dark tones)
  static const Color success = Color(0xFF34D399);
  static const Color successMuted = Color(0xFF0E261C);
  static const Color warning = Color(0xFFFBBF24);
  static const Color warningMuted = Color(0xFF2B210B);
  static const Color danger = Color(0xFFF87171);
  static const Color dangerMuted = Color(0xFF2C1215);
  static const Color info = Color(0xFF60A5FA);
  static const Color infoMuted = Color(0xFF10203A);

  // Text (mirrors GymTokens.dark)
  static const Color textPrimary = Color(0xFFF5F4EF);
  static const Color textSecondary = Color(0xFFA4A8B0);
  static const Color textTertiary = Color(0xFF828791);
  static const Color textDisabled = Color(0xFF5A5F69);

  // Borders & dividers (mirrors GymTokens.dark)
  static const Color border = Color(0xFF262A34);
  static const Color borderSubtle = Color(0xFF1C1F27);
  static const Color divider = Color(0xFF262A34);

  // Neutral scale (Warm Chalk -> Iron Obsidian)
  static const Color neutral50 = Color(0xFFF6F5F1);
  static const Color neutral100 = Color(0xFFEFECE4);
  static const Color neutral200 = Color(0xFFDDD9CE);
  static const Color neutral300 = Color(0xFFA4A8B0);
  static const Color neutral400 = Color(0xFF828791);
  static const Color neutral500 = Color(0xFF5A5F69);
  static const Color neutral600 = Color(0xFF4B5059);
  static const Color neutral700 = Color(0xFF262A34);
  static const Color neutral800 = Color(0xFF1A1D24);
  static const Color neutral900 = Color(0xFF121418);
  static const Color neutral950 = Color(0xFF08090B);

  // Glass
  static Color glassSurface({double opacity = 0.92}) =>
      card.withValues(alpha: opacity);

  static Color glassBorder({double opacity = 0.08}) =>
      textPrimary.withValues(alpha: opacity);
}
