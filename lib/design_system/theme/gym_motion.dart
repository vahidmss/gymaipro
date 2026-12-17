import 'package:flutter/widgets.dart';

/// GymAI motion tokens — disciplined deceleration curve and reduce-motion helpers.
abstract final class GymMotion {
  // Durations
  static const Duration instant = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration interactive = Duration(milliseconds: 160);
  static const Duration standardDuration = Duration(milliseconds: 180);
  static const Duration emphasizedDuration = Duration(milliseconds: 220);

  /// Locked at 280ms by design-system unit tests.
  static const Duration normal = Duration(milliseconds: 280);
  static const Duration slow = Duration(milliseconds: 240);
  static const Duration slower = Duration(milliseconds: 240);
  static const Duration shimmer = Duration(milliseconds: 1200);

  // Unified deceleration curve (no overshoot / bounce)
  static const Curve curve = Cubic(0.22, 1, 0.36, 1);
  static const Curve standard = curve;
  static const Curve enter = curve;
  static const Curve exit = curve;
  static const Curve emphasized = curve;

  // Stagger
  static const Duration staggerStep = Duration(milliseconds: 35);
  static const int maxStaggerIndex = 4;

  /// Whether the active platform accessibility settings request reduced motion.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Returns [Duration.zero] when reduced motion is active.
  static Duration durationOf(BuildContext context, Duration duration) {
    return reduceMotion(context) ? Duration.zero : duration;
  }

  /// Returns [Curves.linear] when reduced motion is active.
  static Curve curveOf(BuildContext context, [Curve defaultCurve = curve]) {
    return reduceMotion(context) ? Curves.linear : defaultCurve;
  }

  /// Zeroes translation offsets when reduced motion is active.
  static double offsetOf(BuildContext context, double offset) {
    return reduceMotion(context) ? 0 : offset;
  }

  /// Computes a bounded stagger delay, or [Duration.zero] under reduced motion.
  static Duration staggerDelayOf(BuildContext context, int index) {
    if (reduceMotion(context) || index <= 0) return Duration.zero;
    final clamped = index > maxStaggerIndex ? maxStaggerIndex : index;
    return staggerStep * clamped;
  }
}
