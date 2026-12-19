import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Atmospheric Iron Obsidian arena stage backdrop for the splash screen.
///
/// Renders immediately on frame 0 via a zero-allocation [CustomPainter]
/// (overhead championship spotlight, subtle Olympic-plate geometric rings,
/// and grounded vignette) while optionally fading in the bundled studio
/// texture (`images/ai_coach_stage_v2.jpg`) once decoded.
class GymSplashBackdrop extends StatelessWidget {
  const new({
    required this.isFailed,
    required this.spotlightIntensity,
    this.showStageTexture = true,
    super.key,
  });

  final bool isFailed;
  final double spotlightIntensity;
  final bool showStageTexture;

  static const String _stageAsset = 'images/ai_coach_stage_v2.jpg';

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodedWidth = math.max(360, (screenWidth * dpr).round().clamp(360, 1280));

    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0C0E12),
                  Color(0xFF08090B),
                  Color(0xFF040506),
                ],
                stops: [0.0, 0.52, 1.0],
              ),
            ),
          ),
          if (showStageTexture)
            IgnorePointer(
              child: Image.asset(
                _stageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                opacity: AlwaysStoppedAnimation<double>(isFailed ? 0.16 : 0.30),
                cacheWidth: decodedWidth,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          IgnorePointer(
            child: CustomPaint(
              painter: _ArenaStagePainter(
                isFailed: isFailed,
                spotlightIntensity: spotlightIntensity,
              ),
              size: Size.infinite,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArenaStagePainter extends CustomPainter {
  const new({
    required this.isFailed,
    required this.spotlightIntensity,
  });

  final bool isFailed;
  final double spotlightIntensity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final rect = Offset.zero & size;
    final shortest = size.shortestSide;
    final centerX = size.width * 0.5;
    final emblemCenterY = size.height * (isFailed ? 0.31 : 0.40);
    final emblemCenter = Offset(centerX, emblemCenterY);
    final intensity = spotlightIntensity.clamp(0.0, 1.0);

    // 1. Overhead arena spotlight descending from the top edge.
    final accent = isFailed
        ? GymTokens.dark.warning.fg
        : GymTokens.dark.accentFill;
    final beamCenter = Offset(centerX, -size.height * 0.06);
    final beamRadius = math.max(size.width * 0.85, size.height * 0.62);

    final beamPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.topCenter,
        radius: 1,
        colors: [
          accent.withValues(alpha: (isFailed ? 0.11 : 0.20) * intensity),
          accent.withValues(alpha: (isFailed ? 0.03 : 0.06) * intensity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.42, 1.0],
      ).createShader(Rect.fromCircle(center: beamCenter, radius: beamRadius));
    canvas.drawRect(rect, beamPaint);

    // 2. Soft halo directly behind the central crest to carve figure-ground depth.
    final haloRadius = math.min(shortest * 0.42, 240).toDouble();
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: (isFailed ? 0.08 : 0.13) * intensity),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: emblemCenter, radius: haloRadius));
    canvas.drawCircle(emblemCenter, haloRadius, haloPaint);

    // 3. Subtle concentric Olympic weight-plate structural rings centered on crest.
    final outerRingRadius = math.min(shortest * 0.38, 224).toDouble();
    final innerRingRadius = math.min(shortest * 0.26, 154).toDouble();

    final subtleRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          accent.withValues(alpha: 0.16 * intensity),
          GymTokens.dark.border.withValues(alpha: 0.22 * intensity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(
        Rect.fromCircle(center: emblemCenter, radius: outerRingRadius),
      );

    canvas.drawCircle(emblemCenter, outerRingRadius, subtleRingPaint);

    final innerRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = GymTokens.dark.borderSubtle.withValues(alpha: 0.46 * intensity);
    canvas.drawCircle(emblemCenter, innerRingRadius, innerRingPaint);

    // 4. Grounding perimeter & lower-horizon vignette for effortless contrast.
    final vignettePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x5508090B),
          Color(0x0008090B),
          Color(0x88040506),
          Color(0xF2040506),
        ],
        stops: [0.0, 0.22, 0.74, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignettePaint);
  }

  @override
  bool shouldRepaint(_ArenaStagePainter oldDelegate) {
    return oldDelegate.isFailed != isFailed ||
        (oldDelegate.spotlightIntensity - spotlightIntensity).abs() > 0.005;
  }
}
