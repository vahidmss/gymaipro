import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

/// Shimmer loading effect overlay that stops its ticker under reduced motion.
class GymShimmer extends StatefulWidget {
  const new({
    required this.child,
    this.baseColor,
    this.highlightColor,
    this.enabled = true,
    super.key,
  });

  final Widget child;
  final Color? baseColor;
  final Color? highlightColor;
  final bool enabled;

  @override
  State<GymShimmer> createState() => _GymShimmerState();
}

class _GymShimmerState extends State<GymShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: GymMotion.shimmer);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant GymShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate = widget.enabled && !GymMotion.reduceMotion(context);
    if (shouldAnimate) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final t = context.tokens;
    final base = widget.baseColor ?? t.skeletonBase;

    if (GymMotion.reduceMotion(context)) {
      return ColorFiltered(
        colorFilter: ColorFilter.mode(base, BlendMode.srcATop),
        child: widget.child,
      );
    }

    final highlight = widget.highlightColor ?? t.skeletonHighlight;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1 - _controller.value * 2, 0),
              end: Alignment(1 - _controller.value * 2, 0),
              colors: <Color>[base, highlight, base],
              stops: const <double>[0.2, 0.5, 0.8],
            ).createShader(bounds);
          },
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Shimmer block with design-system radius.
class GymShimmerBlock extends StatelessWidget {
  const new({
    this.width,
    this.height = 16,
    this.radius = GymRadius.md,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final box = SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: t.skeletonBase,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
    if (GymMotion.reduceMotion(context)) {
      return box;
    }
    return GymShimmer(child: box);
  }
}
