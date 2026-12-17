import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/animations/shimmer.dart';
import 'package:gymaipro/design_system/components/gym_skeleton.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

class DashboardLoadingScreen extends StatelessWidget {
  const DashboardLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ColoredBox(
      color: t.bg,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: const [
          Row(
            textDirection: TextDirection.rtl,
            children: [
              GymShimmerBlock(width: 52, height: 52, radius: 26),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GymShimmerBlock(width: 140, height: 18, radius: 6),
                    SizedBox(height: 8),
                    GymShimmerBlock(width: 200, height: 14, radius: 6),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 20),
          GymSkeleton(variant: GymSkeletonVariant.hero),
          SizedBox(height: 14),
          GymSkeleton(variant: GymSkeletonVariant.card),
          SizedBox(height: 14),
          GymSkeleton(variant: GymSkeletonVariant.card),
        ],
      ),
    );
  }
}
