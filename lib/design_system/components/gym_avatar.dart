import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';

enum GymAvatarSize { sm, md, lg }

/// Circular avatar with optional image, icon, or initials.
class GymAvatar extends StatelessWidget {
  const new({
    this.imageUrl,
    this.initials,
    this.icon,
    this.size = GymAvatarSize.md,
    this.showOnline = false,
    super.key,
  });

  final String? imageUrl;
  final String? initials;
  final IconData? icon;
  final GymAvatarSize size;
  final bool showOnline;

  double get _dimension => switch (size) {
    GymAvatarSize.sm => 32,
    GymAvatarSize.md => 48,
    GymAvatarSize.lg => 64,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dimension = _dimension;
    final Widget content;
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      content = ClipOval(
        child: GymaiNetworkImage(
          imageUrl: imageUrl!,
          width: dimension,
          height: dimension,
          errorWidget: _fallback(t, dimension),
        ),
      );
    } else {
      content = _fallback(t, dimension);
    }

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        content,
        if (showOnline)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: SizedBox(
              width: dimension * 0.28,
              height: dimension * 0.28,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.success.fg,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.bg, width: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _fallback(GymTokens t, double dimension) {
    return Container(
      width: dimension,
      height: dimension,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: t.accentSoft,
        border: Border.all(color: t.accentBorder),
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, color: t.inkAccent, size: dimension * 0.45)
          : Text(
              initials ?? '?',
              style: GymTypography.heading.copyWith(
                color: t.inkAccent,
                fontSize: (dimension * 0.36).clamp(12.0, 24.0),
              ),
            ),
    );
  }
}
