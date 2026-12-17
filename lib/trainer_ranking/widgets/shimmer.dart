import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/animations/shimmer.dart';

class Shimmer extends StatelessWidget {
  const Shimmer({
    required this.width,
    required this.height,
    super.key,
    this.borderRadius,
  });

  final double width;
  final double height;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius?.topLeft.x ?? 12;
    return GymShimmerBlock(
      width: width,
      height: height,
      radius: radius,
    );
  }
}
