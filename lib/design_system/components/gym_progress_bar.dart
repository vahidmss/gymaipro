import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Animated linear progress bar honoring reduced motion.
class GymProgressBar extends StatelessWidget {
  const new({
    required this.value,
    this.height = 8,
    this.animated = true,
    this.color,
    this.backgroundColor,
    super.key,
  });

  final double value;
  final double height;
  final bool animated;
  final Color? color;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final clamped = value.clamp(0.0, 1.0);
    final fillColor = color ?? t.accent;
    final trackColor = backgroundColor ?? t.neutralFill;
    final duration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );
    final shouldAnimate = animated && duration != Duration.zero;

    Widget buildFill(double factor) {
      return FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: factor,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: GymRadius.pill,
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: GymRadius.pill,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ColoredBox(
          color: trackColor,
          child: shouldAnimate
              ? TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: clamped),
                  duration: duration,
                  curve: GymMotion.curveOf(context),
                  builder: (context, animatedValue, _) =>
                      buildFill(animatedValue),
                )
              : buildFill(clamped),
        ),
      ),
    );
  }
}
