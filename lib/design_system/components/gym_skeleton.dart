import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/animations/shimmer.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';

enum GymSkeletonVariant { hero, card, timeline, chatBubble }

/// Skeleton placeholder with shimmer for loading states.
class GymSkeleton extends StatelessWidget {
  const new({
    this.variant = GymSkeletonVariant.card,
    this.width,
    this.height,
    super.key,
  });

  final GymSkeletonVariant variant;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return switch (variant) {
      GymSkeletonVariant.hero => _HeroSkeleton(width: width, height: height),
      GymSkeletonVariant.card => _CardSkeleton(width: width, height: height),
      GymSkeletonVariant.timeline => _TimelineSkeleton(width: width),
      GymSkeletonVariant.chatBubble => _ChatBubbleSkeleton(width: width),
    };
  }
}

class _HeroSkeleton extends StatelessWidget {
  const new({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: width ?? double.infinity,
      height: height ?? 140,
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusLg,
        border: Border.all(color: t.borderSubtle),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GymShimmerBlock(width: 120, height: 18, radius: GymRadius.sm),
          SizedBox(height: GymSpacing.lg),
          GymShimmerBlock(height: 14, radius: GymRadius.sm),
          SizedBox(height: GymSpacing.sm),
          GymShimmerBlock(width: 200, height: 14, radius: GymRadius.sm),
        ],
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const new({this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fixedHeight = height;

    return Container(
      width: width ?? double.infinity,
      height: fixedHeight,
      constraints: fixedHeight == null
          ? const BoxConstraints(minHeight: 96)
          : null,
      padding: GymSpacing.paddingLg,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      clipBehavior: Clip.hardEdge,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          GymShimmerBlock(width: 80, height: 12, radius: GymRadius.sm),
          SizedBox(height: GymSpacing.md),
          GymShimmerBlock(height: 20, radius: GymRadius.sm),
        ],
      ),
    );
  }
}

class _TimelineSkeleton extends StatelessWidget {
  const new({this.width});

  final double? width;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        GymShimmer(
          child: SizedBox(
            width: 10,
            height: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.skeletonBase,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
        const SizedBox(width: GymSpacing.md),
        Expanded(
          child: Container(
            width: width ?? double.infinity,
            height: 72,
            padding: GymSpacing.paddingMd,
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: GymRadius.radiusMd,
              border: Border.all(color: t.borderSubtle),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                GymShimmerBlock(width: 100, height: 12),
                SizedBox(height: GymSpacing.sm),
                GymShimmerBlock(height: 12),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChatBubbleSkeleton extends StatelessWidget {
  const new({this.width});

  final double? width;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: width ?? 240,
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(
          horizontal: GymSpacing.lg,
          vertical: GymSpacing.md,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: const BorderRadiusDirectional.only(
            topStart: Radius.circular(GymRadius.md),
            topEnd: Radius.circular(GymRadius.md),
            bottomEnd: Radius.circular(GymRadius.md),
            bottomStart: Radius.circular(GymRadius.sm),
          ),
          border: Border.all(color: t.borderSubtle),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            GymShimmerBlock(height: 12),
            SizedBox(height: GymSpacing.sm),
            GymShimmerBlock(width: 140, height: 12),
          ],
        ),
      ),
    );
  }
}
