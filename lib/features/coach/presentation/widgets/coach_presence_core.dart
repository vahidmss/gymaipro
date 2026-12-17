import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// هسته زنده و بیومتریک مربی هوشمند GymAI — کرنومتر طلایی با یک کنترلر سبک و احترام کامل به disableAnimations.
class CoachPresenceCore extends StatefulWidget {
  const CoachPresenceCore({
    this.size = 132,
    this.compact = false,
    this.onDarkStage = false,
    super.key,
  });

  final double size;
  final bool compact;
  final bool onDarkStage;

  @override
  State<CoachPresenceCore> createState() => _CoachPresenceCoreState();
}

class _CoachPresenceCoreState extends State<CoachPresenceCore>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep;
  bool _animating = false;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = GymMotion.reduceMotion(context) || widget.compact;
    if (reduce) {
      if (_animating) {
        _sweep.stop();
        _animating = false;
      }
    } else if (!_animating) {
      _animating = true;
      unawaited(_sweep.repeat());
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const goldBright = Color(0xFFFFD05A);
    const goldFill = Color(0xFFF2B738);
    const obsidianCore = Color(0xFF0C0E13);

    if (widget.compact) {
      final bg = widget.onDarkStage ? const Color(0xFF231B0A) : t.accentSoft;
      final border = widget.onDarkStage
          ? const Color(0x70F2B738)
          : t.accentBorder;
      final iconColor = widget.onDarkStage ? goldBright : t.inkAccent;
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: bg,
          border: Border.all(color: border),
        ),
        child: Center(
          child: Icon(
            LucideIcons.sparkles,
            size: (widget.size * 0.48).clamp(14.0, 22.0),
            color: iconColor,
          ),
        ),
      );
    }

    final size = widget.size;
    final innerSize = size * 0.62;

    return SizedBox(
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: _sweep,
        builder: (context, child) {
          final tVal = _sweep.value;
          final breath = (math.sin(tVal * math.pi * 4) + 1) / 2;
          return Stack(
            alignment: Alignment.center,
            children: [
              // هاله نرم طلایی قهرمانی زیر هسته
              Container(
                width: size * (0.86 + breath * 0.06),
                height: size * (0.86 + breath * 0.06),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: goldFill.withValues(
                        alpha: 0.16 + breath * 0.10,
                      ),
                      blurRadius: 28,
                      spreadRadius: 2,
                    ),
                  ],
                ),
              ),

              // حلقه‌های دقیق کرنومتریک و قوس چرخان طلایی
              CustomPaint(
                size: Size(size, size),
                painter: _BiometricCorePainter(
                  phase: tVal,
                  gold: goldFill,
                  goldBright: goldBright,
                ),
              ),

              // دیسک مرکزی کربن آهنی با حاشیه فلزی طلایی و مونوگرام
              ?child,
            ],
          );
        },
        child: Container(
          width: innerSize,
          height: innerSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const RadialGradient(
              center: Alignment(0, -0.35),
              radius: 0.95,
              colors: [Color(0xFF1F232C), obsidianCore],
            ),
            border: Border.all(color: goldFill.withValues(alpha: 0.85), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.sparkles,
                size: (innerSize * 0.30).clamp(18.0, 28.0),
                color: goldBright,
              ),
              if (innerSize >= 66) ...[
                const SizedBox(height: 3),
                Text(
                  'GymAI',
                  style: GymTypography.metaStrong.copyWith(
                    fontSize: 12,
                    color: const Color(0xFFF5F4EF),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BiometricCorePainter extends CustomPainter {
  const _BiometricCorePainter({
    required this.phase,
    required this.gold,
    required this.goldBright,
  });

  final double phase;
  final Color gold;
  final Color goldBright;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerR = size.width / 2 - 2;
    final midR = size.width * 0.41;

    // ۱) حلقه ظریف بیرونی
    final baseRing = Paint()
      ..color = gold.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(center, outerR, baseRing);

    // ۲) ۴۸ تیک دقیق کرنومتری
    const ticks = 48;
    final tickPaint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < ticks; i++) {
      final angle = (i / ticks) * math.pi * 2;
      final isMajor = i % 4 == 0;
      final len = isMajor ? 5.5 : 2.8;
      tickPaint
        ..color = gold.withValues(alpha: isMajor ? 0.55 : 0.22)
        ..strokeWidth = isMajor ? 1.4 : 0.9;
      final p1 = Offset(
        center.dx + math.cos(angle) * (outerR - len),
        center.dy + math.sin(angle) * (outerR - len),
      );
      final p2 = Offset(
        center.dx + math.cos(angle) * outerR,
        center.dy + math.sin(angle) * outerR,
      );
      canvas.drawLine(p1, p2, tickPaint);
    }

    // ۳) قوس چرخان طلایی بیرونی
    final sweepStart = phase * math.pi * 2 - math.pi / 2;
    final arcRect = Rect.fromCircle(center: center, radius: outerR);
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.pi * 0.65,
        colors: [
          gold.withValues(alpha: 0),
          gold.withValues(alpha: 0.7),
          goldBright,
        ],
        transform: GradientRotation(sweepStart),
      ).createShader(arcRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arcRect, sweepStart, math.pi * 0.65, false, sweepPaint);

    // ۴) حلقه معکوس میانی
    final innerStart = -phase * math.pi * 2;
    final midRect = Rect.fromCircle(center: center, radius: midR);
    final midPaint = Paint()
      ..color = gold.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(midRect, innerStart, math.pi * 0.45, false, midPaint);
    canvas.drawArc(
      midRect,
      innerStart + math.pi,
      math.pi * 0.45,
      false,
      midPaint,
    );
  }

  @override
  bool shouldRepaint(_BiometricCorePainter oldDelegate) =>
      oldDelegate.phase != phase;
}
