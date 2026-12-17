import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/navigation/constants/navigation_constants.dart';

class GymaiLogo extends StatelessWidget {
  const GymaiLogo({
    super.key,
    this.size = NavigationConstants.defaultLogoSize,
    this.isAnimated = NavigationConstants.defaultLogoAnimation,
  });

  final double size;
  final bool isAnimated;

  static const String _logoLight = 'images/logoforlightmode.png';
  static const String _logoDark = 'images/logofordarkmode.png';

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final assetPath = Theme.of(context).brightness == Brightness.dark
        ? _logoDark
        : _logoLight;

    return SizedBox(
      height: size,
      child: Image.asset(
        assetPath,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        semanticLabel: 'GYM AI',
        errorBuilder: (context, error, stackTrace) {
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'GYM AI',
                maxLines: 1,
                style: GymTypography.brandWordmark.copyWith(
                  color: t.textPrimary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
