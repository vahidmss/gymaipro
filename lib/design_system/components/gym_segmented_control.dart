import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Option descriptor for [GymSegmentedControl].
@immutable
class GymSegmentOption<T> {
  const new({
    required this.value,
    required this.label,
    this.count,
    this.icon,
  });

  final T value;
  final String label;
  final int? count;
  final IconData? icon;
}

/// Connected RTL-aware segmented selector with smooth sliding thumb.
class GymSegmentedControl<T> extends StatelessWidget {
  const new({
    required this.options,
    required this.selected,
    required this.onChanged,
    this.compact = false,
    super.key,
  });

  final List<GymSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool compact;

  static const BorderRadius _thumbRadius = BorderRadius.all(Radius.circular(9));

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) return const SizedBox.shrink();

    final t = context.tokens;
    final selectedIndex = options.indexWhere((o) => o.value == selected);
    final hasSelection = selectedIndex >= 0;
    final alignX = options.length <= 1
        ? 0.0
        : -1.0 + (2.0 * (hasSelection ? selectedIndex : 0) / (options.length - 1));
    final thumbBg = t.isDark ? t.accentSoft : t.surface;
    final thumbBorder = t.isDark ? t.accentBorder : t.border;
    final activeFg = t.isDark ? t.inkAccent : t.textPrimary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 2 : 3),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final segmentWidth = constraints.maxWidth / options.length;
            return Stack(
              children: <Widget>[
                if (hasSelection)
                  Positioned.fill(
                    child: AnimatedAlign(
                      alignment: AlignmentDirectional(alignX, 0),
                      duration: GymMotion.durationOf(
                        context,
                        GymMotion.interactive,
                      ),
                      curve: GymMotion.curveOf(context),
                      child: SizedBox(
                        width: segmentWidth,
                        height: double.infinity,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: thumbBg,
                            borderRadius: _thumbRadius,
                            border: Border.all(color: thumbBorder),
                          ),
                        ),
                      ),
                    ),
                  ),
                Row(
                  children: <Widget>[
                    for (final option in options)
                      Expanded(
                        child: _SegmentButton<T>(
                          option: option,
                          isSelected: option.value == selected,
                          compact: compact,
                          activeFg: activeFg,
                          onTap: () {
                            if (option.value != selected) {
                              onChanged(option.value);
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SegmentButton<T> extends StatelessWidget {
  const new({
    required this.option,
    required this.isSelected,
    required this.compact,
    required this.activeFg,
    required this.onTap,
  });

  final GymSegmentOption<T> option;
  final bool isSelected;
  final bool compact;
  final Color activeFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = isSelected ? activeFg : t.textSecondary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: option.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: GymSegmentedControl._thumbRadius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? GymSpacing.sm : GymSpacing.md,
                vertical: GymSpacing.sm,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (option.icon != null) ...<Widget>[
                    Icon(option.icon, size: 15, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.metaStrong.copyWith(color: fg),
                    ),
                  ),
                  if (option.count != null) ...<Widget>[
                    const SizedBox(width: 6),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (t.isDark ? t.surface : t.accentSoft)
                            : t.surface,
                        borderRadius: GymRadius.pill,
                        border: Border.all(
                          color: isSelected ? t.accentBorder : t.borderSubtle,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: compact ? 5 : 6,
                          vertical: 1,
                        ),
                        child: Text(
                          GymNumbers.integer(option.count!),
                          style: GymTypography.consoleDenseStrong.copyWith(
                            color: isSelected ? t.inkAccent : t.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
