import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Static GPU-cached Iron Obsidian & Championship Gold studio backdrop.
///
/// Painted once inside a [RepaintBoundary] (`shouldRepaint => false`) and
/// using direct image alpha modulation (`AlwaysStoppedAnimation`) with
/// `cacheWidth` to avoid offscreen `saveLayer` passes during page swipes.
class WelcomeStudioBackdrop extends StatelessWidget {
  const new({
    this.showStageTexture = true,
    super.key,
  });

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
                stops: [0.0, 0.50, 1.0],
              ),
            ),
          ),
          if (showStageTexture)
            IgnorePointer(
              child: Image.asset(
                _stageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                opacity: const AlwaysStoppedAnimation<double>(0.28),
                cacheWidth: decodedWidth,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          const IgnorePointer(
            child: CustomPaint(
              painter: _WelcomeSpotlightPainter(),
              size: Size.infinite,
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeSpotlightPainter extends CustomPainter {
  const new();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const t = GymTokens.dark;
    final rect = Offset.zero & size;
    final centerX = size.width * 0.5;
    final stageCenter = Offset(centerX, size.height * 0.35);

    // 1. Overhead Championship Gold studio cone.
    final beamCenter = Offset(centerX, -size.height * 0.05);
    final beamRadius = math.max(size.width * 0.88, size.height * 0.58);
    final beamPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.topCenter,
        radius: 1,
        colors: [
          t.accentFill.withValues(alpha: 0.19),
          t.accentFill.withValues(alpha: 0.05),
          Colors.transparent,
        ],
        stops: const [0.0, 0.44, 1.0],
      ).createShader(Rect.fromCircle(center: beamCenter, radius: beamRadius));
    canvas.drawRect(rect, beamPaint);

    // 2. Soft focal halo behind the live product UI stage.
    final haloRadius = math.min(size.shortestSide * 0.50, 280).toDouble();
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          t.accentFill.withValues(alpha: 0.10),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: stageCenter, radius: haloRadius));
    canvas.drawCircle(stageCenter, haloRadius, haloPaint);

    // 3. Subtle concentric Olympic plate arc framing the upper stage.
    final arcRadius = math.min(size.shortestSide * 0.45, 250).toDouble();
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          t.accentFill.withValues(alpha: 0.14),
          t.border.withValues(alpha: 0.16),
          Colors.transparent,
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: stageCenter, radius: arcRadius));
    canvas.drawCircle(stageCenter, arcRadius, ringPaint);

    // 4. Lower-third obsidian clearing for effortless Persian typography contrast.
    final vignettePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x4008090B),
          Color(0x0008090B),
          Color(0xB308090B),
          Color(0xF8040506),
        ],
        stops: [0.0, 0.22, 0.62, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignettePaint);
  }

  @override
  bool shouldRepaint(_WelcomeSpotlightPainter oldDelegate) => false;
}
