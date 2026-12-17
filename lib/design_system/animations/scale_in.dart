import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';

/// Scale-in entrance animation respecting platform reduced-motion settings.
class GymScaleIn extends StatelessWidget {
  const new({
    required this.child,
    this.duration = GymMotion.standardDuration,
    this.curve = GymMotion.curve,
    this.beginScale = 0.94,
    super.key,
  });

  final Widget child;
  final Duration duration;
  final Curve curve;
  final double beginScale;

  @override
  Widget build(BuildContext context) {
    if (GymMotion.reduceMotion(context)) {
      return child;
    }

    final effectiveDuration = GymMotion.durationOf(context, duration);
    if (effectiveDuration == Duration.zero) {
      return child;
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: beginScale, end: 1),
      duration: effectiveDuration,
      curve: GymMotion.curveOf(context, curve),
      builder: (context, value, child) {
        return Transform.scale(scale: value, child: child);
      },
      child: child,
    );
  }
}
