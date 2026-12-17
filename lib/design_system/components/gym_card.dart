import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

enum GymCardVariant {
  hero,
  metric,
  insight,
  action,
  warning,
  timeline,
  glass,
  compact,
}

/// Base flat tonal card container with design-system variants.
class GymCard extends StatelessWidget {
  const new({
    required this.child,
    this.variant = GymCardVariant.insight,
    this.padding,
    this.onTap,
    super.key,
  });

  final Widget child;
  final GymCardVariant variant;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final decoration = _decoration(context);
    final resolvedPadding = padding ?? _defaultPadding();
    final radius = decoration.borderRadius;
    final inkRadius = radius is BorderRadius ? radius : GymRadius.radiusMd;

    if (onTap == null) {
      return Container(
        width: double.infinity,
        padding: resolvedPadding,
        decoration: decoration,
        child: child,
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: Ink(
        width: double.infinity,
        decoration: decoration,
        child: InkWell(
          onTap: onTap,
          borderRadius: inkRadius,
          child: Padding(padding: resolvedPadding, child: child),
        ),
      ),
    );
  }

  EdgeInsetsGeometry _defaultPadding() {
    return variant == GymCardVariant.compact
        ? GymSpacing.paddingMd
        : GymSpacing.card;
  }

  BoxDecoration _decoration(BuildContext context) {
    final t = context.tokens;

    return switch (variant) {
      GymCardVariant.hero => BoxDecoration(
        color: t.surfaceElevated,
        borderRadius: GymRadius.radiusLg,
        border: Border.all(color: t.accentBorder),
      ),
      GymCardVariant.metric => BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      GymCardVariant.insight => BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      GymCardVariant.action => BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.accentBorder),
      ),
      GymCardVariant.warning => BoxDecoration(
        color: t.warning.bg,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.warning.border),
      ),
      GymCardVariant.timeline => BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      GymCardVariant.glass => BoxDecoration(
        color: t.surfaceElevated,
        borderRadius: GymRadius.radiusLg,
        border: Border.all(color: t.border),
      ),
      GymCardVariant.compact => BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
    };
  }
}

/// Expandable card with header and collapsible body.
class GymExpandableCard extends StatefulWidget {
  const new({
    required this.title,
    required this.child,
    this.subtitle,
    this.initiallyExpanded = false,
    this.variant = GymCardVariant.insight,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final bool initiallyExpanded;
  final GymCardVariant variant;

  @override
  State<GymExpandableCard> createState() => _GymExpandableCardState();
}

class _GymExpandableCardState extends State<GymExpandableCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return GymCard(
      variant: widget.variant,
      padding: GymSpacing.paddingLg,
      onTap: () => setState(() => _expanded = !_expanded),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.title,
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    if (widget.subtitle != null) ...<Widget>[
                      const SizedBox(height: GymSpacing.xs),
                      Text(
                        widget.subtitle!,
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                _expanded ? Icons.expand_less : Icons.expand_more,
                color: t.textSecondary,
              ),
            ],
          ),
          if (_expanded) ...<Widget>[
            const SizedBox(height: GymSpacing.lg),
            widget.child,
          ],
        ],
      ),
    );
  }
}
