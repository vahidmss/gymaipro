import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Static GPU-cached Iron Obsidian & Championship Gold backdrop for smart auth.
///
/// Never resizes or repaints while the soft keyboard animates or as the user
/// types, eliminating offscreen `saveLayer` overhead on Android devices.
class SmartAuthBackdrop extends StatelessWidget {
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
                stops: [0.0, 0.54, 1.0],
              ),
            ),
          ),
          if (showStageTexture)
            IgnorePointer(
              child: Image.asset(
                _stageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                opacity: const AlwaysStoppedAnimation<double>(0.22),
                cacheWidth: decodedWidth,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          const IgnorePointer(
            child: CustomPaint(
              painter: _AuthSpotlightPainter(),
              size: Size.infinite,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthSpotlightPainter extends CustomPainter {
  const new();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const t = GymTokens.dark;
    final rect = Offset.zero & size;
    final beamCenter = Offset(size.width * 0.5, -size.height * 0.08);
    final beamRadius = math.max(size.width * 0.85, size.height * 0.52);

    final beamPaint = Paint()
      ..shader = RadialGradient(
        center: Alignment.topCenter,
        radius: 1,
        colors: [
          t.accentFill.withValues(alpha: 0.16),
          t.accentFill.withValues(alpha: 0.04),
          Colors.transparent,
        ],
        stops: const [0.0, 0.42, 1.0],
      ).createShader(Rect.fromCircle(center: beamCenter, radius: beamRadius));
    canvas.drawRect(rect, beamPaint);

    final vignettePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x3808090B),
          Color(0x0008090B),
          Color(0x99040506),
          Color(0xF5040506),
        ],
        stops: [0.0, 0.25, 0.72, 1.0],
      ).createShader(rect);
    canvas.drawRect(rect, vignettePaint);
  }

  @override
  bool shouldRepaint(_AuthSpotlightPainter oldDelegate) => false;
}
