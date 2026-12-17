import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';

/// Fade + slide entrance animation respecting platform reduced-motion settings.
class GymFadeSlide extends StatelessWidget {
  const new({
    required this.child,
    this.duration = GymMotion.standardDuration,
    this.curve = GymMotion.curve,
    this.offsetY = 12,
    this.delay = Duration.zero,
    super.key,
  });

  final Widget child;
  final Duration duration;
  final Curve curve;
  final double offsetY;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (GymMotion.reduceMotion(context)) {
      return child;
    }

    final effectiveDuration = GymMotion.durationOf(context, duration);
    final effectiveDelay = GymMotion.durationOf(context, delay);
    final effectiveOffsetY = GymMotion.offsetOf(context, offsetY);

    if (effectiveDuration == Duration.zero) {
      return child;
    }

    final totalMs =
        effectiveDuration.inMilliseconds + effectiveDelay.inMilliseconds;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: effectiveDuration + effectiveDelay,
      curve: GymMotion.curveOf(context, curve),
      builder: (context, value, child) {
        final adjusted = effectiveDelay == Duration.zero
            ? value
            : ((value * totalMs - effectiveDelay.inMilliseconds) /
                      effectiveDuration.inMilliseconds)
                  .clamp(0.0, 1.0);
        return Opacity(
          opacity: adjusted,
          child: Transform.translate(
            offset: Offset(0, effectiveOffsetY * (1 - adjusted)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
