import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Shared chrome decoration for bottom bars (flat hairline surface).
class NavigationChromeBar {
  NavigationChromeBar._();

  static BoxDecoration barDecoration(BuildContext context) {
    final t = context.tokens;
    return BoxDecoration(
      color: t.chrome,
      border: Border(
        top: BorderSide(color: t.borderSubtle),
      ),
    );
  }

  /// Surface fill for controls seated inside bottom chrome bars.
  static Color innerWellColor(BuildContext context) {
    return context.tokens.neutralFill;
  }
}
