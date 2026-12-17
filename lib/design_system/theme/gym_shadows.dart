import 'package:flutter/material.dart';

/// Subtle neutral elevation shadows — zero colored glow.
abstract final class GymShadows {
  static const List<BoxShadow> small = <BoxShadow>[
    BoxShadow(
      color: Color(0x0D000000),
      blurRadius: 6,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> medium = <BoxShadow>[
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x08000000),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> large = <BoxShadow>[
    BoxShadow(
      color: Color(0x1F000000),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
    BoxShadow(
      color: Color(0x0A000000),
      blurRadius: 6,
      offset: Offset(0, 2),
    ),
  ];

  /// Legacy alias mapped to crisp neutral ambient shadow (zero colored glow).
  static const List<BoxShadow> goldGlow = <BoxShadow>[
    BoxShadow(
      color: Color(0x17000000),
      blurRadius: 14,
      offset: Offset(0, 4),
    ),
  ];

  /// Legacy alias mapped to [goldGlow] (zero colored glow).
  static const List<BoxShadow> glow = goldGlow;
}
