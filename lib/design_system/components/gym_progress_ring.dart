import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Animated circular progress ring honoring reduced motion and tabular figures.
class GymProgressRing extends StatelessWidget {
  const new({
    required this.value,
    this.size = 72,
    this.strokeWidth = 8,
    this.animated = true,
    this.color,
    this.trackColor,
    this.labelColor,
    this.label,
    super.key,
  });

  final double value;
  final double size;
  final double strokeWidth;
  final bool animated;
  final Color? color;
  final Color? trackColor;
  final Color? labelColor;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final clamped = value.clamp(0.0, 1.0);
    final ringColor = color ?? t.accent;
    final ringTrackColor = trackColor ?? t.neutralFill;
    final ringLabelColor = labelColor ?? t.textPrimary;
    final duration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );
    final shouldAnimate = animated && duration != Duration.zero;

    Widget ring(double progress) {
      return CustomPaint(
        size: Size(size, size),
        painter: _RingPainter(
          progress: progress,
          strokeWidth: strokeWidth,
          color: ringColor,
          trackColor: ringTrackColor,
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (shouldAnimate)
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: clamped),
              duration: duration,
              curve: GymMotion.curveOf(context),
              builder: (context, animatedValue, _) => ring(animatedValue),
            )
          else
            ring(clamped),
          if (label != null)
            Text(
              label!,
              style: GymTypography.metaStrong.tabular.copyWith(
                color: ringLabelColor,
              ),
            ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  new({
    required this.progress,
    required this.strokeWidth,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, trackPaint);

    if (progress > 0) {
      final progressPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}
