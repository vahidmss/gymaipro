import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Vector-drawn GymAI Championship Barbell Crest with machined chronograph ring.
///
/// Renders cleanly at any pixel ratio without raster upscaling or watermarks.
/// In loading mode, a restrained Championship Gold calibration arc sweeps along
/// the 36-tick outer iron plate ring. In failure mode, the inner medallion
/// cross-fades cleanly to the supplied semantic [failureIcon] without shifting
/// vertical layout.
class GymSplashEmblem extends StatelessWidget {
  const new({
    required this.size,
    required this.sweepProgress,
    required this.shimmerProgress,
    required this.isFailed,
    required this.reduceMotion,
    this.failureIcon,
    this.failureColor,
    super.key,
  });

  final double size;
  final double sweepProgress;
  final double shimmerProgress;
  final bool isFailed;
  final bool reduceMotion;
  final IconData? failureIcon;
  final Color? failureColor;

  @override
  Widget build(BuildContext context) {
    final activeTone = failureColor ?? GymTokens.dark.warning.fg;
    final switchDuration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );

    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: _GymCrestRingPainter(
                sweepProgress: sweepProgress,
                shimmerProgress: shimmerProgress,
                isFailed: isFailed,
                reduceMotion: reduceMotion,
                failureColor: activeTone,
              ),
            ),
            AnimatedSwitcher(
              duration: switchDuration,
              switchInCurve: GymMotion.curve,
              switchOutCurve: GymMotion.curve,
              child: isFailed && failureIcon != null
                  ? Icon(
                      failureIcon,
                      key: ValueKey<IconData>(failureIcon!),
                      size: size * 0.28,
                      color: activeTone,
                    )
                  : CustomPaint(
                      key: const ValueKey<String>('gymai_barbell_mark'),
                      size: Size.square(size * 0.56),
                      painter: _GymBarbellMarkPainter(
                        shimmerProgress: reduceMotion ? 0.5 : shimmerProgress,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GymCrestRingPainter extends CustomPainter {
  const new({
    required this.sweepProgress,
    required this.shimmerProgress,
    required this.isFailed,
    required this.reduceMotion,
    required this.failureColor,
  });

  final double sweepProgress;
  final double shimmerProgress;
  final bool isFailed;
  final bool reduceMotion;
  final Color failureColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.5;
    final outerTrackRadius = radius - 3;
    final tickOuter = radius - 8;
    final medallionRadius = radius * 0.72;

    // 1. Machined outer iron track.
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = isFailed
          ? failureColor.withValues(alpha: 0.24)
          : GymTokens.dark.border.withValues(alpha: 0.78);
    canvas.drawCircle(center, outerTrackRadius, trackPaint);

    // 2. 36 calibrated chronograph / competition plate ticks.
    const tickCount = 36;
    final activeAngle = (-math.pi / 2) + (sweepProgress * math.pi * 2);
    final tickPaint = Paint()..strokeCap = StrokeCap.round;

    for (var i = 0; i < tickCount; i++) {
      final angle = (-math.pi / 2) + (i / tickCount) * math.pi * 2;
      final isMajor = i % 3 == 0;
      final tickLen = isMajor ? 5.5 : 3.0;
      final startR = tickOuter - tickLen;

      var tickColor = GymTokens.dark.border.withValues(
        alpha: isMajor ? 0.75 : 0.35,
      );

      if (!isFailed && !reduceMotion) {
        final delta = _angularDistance(angle, activeAngle);
        if (delta < 0.75) {
          final proximity = 1.0 - (delta / 0.75);
          tickColor = Color.lerp(
            tickColor,
            GymTokens.dark.accentStrong,
            proximity * 0.85,
          )!;
        }
      } else if (isFailed && isMajor) {
        tickColor = failureColor.withValues(alpha: 0.40);
      }

      tickPaint
        ..color = tickColor
        ..strokeWidth = isMajor ? 1.4 : 1.0;

      final p1 = Offset(
        center.dx + math.cos(angle) * startR,
        center.dy + math.sin(angle) * startR,
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * tickOuter,
        center.dy + math.sin(angle) * tickOuter,
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // 3. Sweeping Championship Gold calibration arc during loading.
    if (!isFailed) {
      final arcRect = Rect.fromCircle(center: center, radius: outerTrackRadius);
      if (reduceMotion) {
        final staticArcPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = GymTokens.dark.accentFill.withValues(alpha: 0.85);
        canvas.drawCircle(center, outerTrackRadius, staticArcPaint);
      } else {
        const sweepAngle = math.pi * 0.58;
        final startAngle = activeAngle - sweepAngle;
        final arcPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..shader = SweepGradient(
            endAngle: sweepAngle,
            colors: [
              GymTokens.dark.accentFill.withValues(alpha: 0),
              GymTokens.dark.accentFill.withValues(alpha: 0.65),
              GymTokens.dark.accentStrong,
            ],
            stops: const [0.0, 0.65, 1.0],
            transform: GradientRotation(startAngle),
          ).createShader(arcRect);
        canvas.drawArc(arcRect, startAngle, sweepAngle, false, arcPaint);

        // Crisp leading calibration point.
        final leadPoint = Offset(
          center.dx + math.cos(activeAngle) * outerTrackRadius,
          center.dy + math.sin(activeAngle) * outerTrackRadius,
        );
        final pointGlow = Paint()
          ..color = GymTokens.dark.accentStrong.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
        canvas
          ..drawCircle(leadPoint, 3.2, pointGlow)
          ..drawCircle(
            leadPoint,
            2.1,
            Paint()..color = const Color(0xFFFFF2CC),
          );
      }
    }

    // 4. Inner forged obsidian medallion with overhead specular rim.
    final medallionRect = Rect.fromCircle(
      center: center,
      radius: medallionRadius,
    );
    final medallionFill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF171A21),
          Color(0xFF0E1015),
          Color(0xFF08090B),
        ],
        stops: [0.0, 0.52, 1.0],
      ).createShader(medallionRect);
    canvas.drawCircle(center, medallionRadius, medallionFill);

    final rimColor = isFailed ? failureColor : GymTokens.dark.accentFill;
    final medallionRim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          rimColor.withValues(alpha: 0.62),
          GymTokens.dark.border.withValues(alpha: 0.55),
          GymTokens.dark.borderSubtle.withValues(alpha: 0.35),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(medallionRect);
    canvas.drawCircle(center, medallionRadius, medallionRim);
  }

  double _angularDistance(double a, double b) {
    var diff = (a - b) % (math.pi * 2);
    if (diff > math.pi) diff -= math.pi * 2;
    if (diff < -math.pi) diff += math.pi * 2;
    return diff.abs();
  }

  @override
  bool shouldRepaint(_GymCrestRingPainter oldDelegate) {
    return oldDelegate.isFailed != isFailed ||
        oldDelegate.reduceMotion != reduceMotion ||
        oldDelegate.failureColor != failureColor ||
        (oldDelegate.sweepProgress - sweepProgress).abs() > 0.002 ||
        (oldDelegate.shimmerProgress - shimmerProgress).abs() > 0.005;
  }
}

/// Standalone vector GymAI circular barbell crest for compact brand lockups.
class GymBarbellMark extends StatelessWidget {
  const new({
    required this.size,
    this.shimmerProgress = 0.5,
    super.key,
  });

  final double size;
  final double shimmerProgress;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _GymBarbellMarkPainter(shimmerProgress: shimmerProgress),
      ),
    );
  }
}

/// Crisp vector rendering of the official GymAI circular barbell emblem.
class _GymBarbellMarkPainter extends CustomPainter {
  const new({required this.shimmerProgress});

  final double shimmerProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.5);
    final unit = math.min(w, h);

    // Brushed Championship Gold linear sheen sweeping subtly across the metal.
    final shift = (shimmerProgress * 2.0) - 1.0;
    final goldShader = LinearGradient(
      begin: Alignment(-1.2 + shift * 0.6, -1),
      end: Alignment(1.2 + shift * 0.6, 1),
      colors: const [
        Color(0xFFC89122),
        Color(0xFFF2B738),
        Color(0xFFFFE599),
        Color(0xFFF2B738),
        Color(0xFFB57E16),
      ],
      stops: const [0.0, 0.34, 0.50, 0.66, 1.0],
    ).createShader(Offset.zero & size);

    final fillPaint = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.fill;

    final ringPaint = Paint()
      ..shader = goldShader
      ..style = PaintingStyle.stroke
      ..strokeWidth = unit * 0.062;

    // Signature GymAI enclosing circle.
    canvas.drawCircle(center, unit * 0.455, ringPaint);

    // Central barbell shaft.
    final shaftHeight = unit * 0.072;
    final shaftRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: unit * 0.64, height: shaftHeight),
      Radius.circular(shaftHeight * 0.5),
    );
    canvas.drawRRect(shaftRect, fillPaint);

    // Symmetrical 3-plate competition barbell stacks (inner, mid, outer).
    void drawPlatePair(double dxFactor, double widthFactor, double heightFactor) {
      final plateW = unit * widthFactor;
      final plateH = unit * heightFactor;
      final radius = Radius.circular(plateW * 0.45);
      final dx = unit * dxFactor;

      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(center.dx - dx, center.dy),
              width: plateW,
              height: plateH,
            ),
            radius,
          ),
          fillPaint,
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(center.dx + dx, center.dy),
              width: plateW,
              height: plateH,
            ),
            radius,
          ),
          fillPaint,
        );
    }

    drawPlatePair(0.185, 0.066, 0.34);
    drawPlatePair(0.268, 0.056, 0.24);
    drawPlatePair(0.338, 0.044, 0.145);
  }

  @override
  bool shouldRepaint(_GymBarbellMarkPainter oldDelegate) {
    return (oldDelegate.shimmerProgress - shimmerProgress).abs() > 0.008;
  }
}
