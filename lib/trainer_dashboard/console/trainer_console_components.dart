import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TrainerPanel extends StatelessWidget {
  const TrainerPanel({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(14),
    this.radius = TrainerConsoleRadii.lg,
    this.borderColor,
    this.backgroundColor,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? borderColor;
  final Color? backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final decoration = BoxDecoration(
      color: backgroundColor ?? p.surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor ?? p.border),
    );
    if (onTap == null) {
      return DecoratedBox(
        decoration: decoration,
        child: Padding(padding: padding, child: child),
      );
    }
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Ink(
          decoration: decoration,
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class TrainerSectionHeader extends StatelessWidget {
  const TrainerSectionHeader({
    required this.title,
    super.key,
    this.subtitle,
    this.icon,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.accentSoft,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: p.accentBorder),
            ),
            child: SizedBox(
              width: 30,
              height: 30,
              child: Icon(icon, size: 15, color: p.accent),
            ),
          ),
          const SizedBox(width: 10),
        ] else ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(99),
            ),
            child: const SizedBox(width: 3.5, height: 18),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class TrainerStatusPill extends StatelessWidget {
  const TrainerStatusPill({
    required this.label,
    super.key,
    this.tone = TrainerTone.neutral,
    this.icon,
    this.compact = false,
  });

  final String label;
  final TrainerTone tone;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final colors = p.tone(tone);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: colors.border),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 7 : 9,
          vertical: compact ? 2.5 : 4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: compact ? 11 : 12.5, color: colors.fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: compact ? 10.5 : 11,
                  fontWeight: FontWeight.w700,
                  color: colors.fg,
                  fontFeatures: TrainerConsoleFormat.tabularFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TrainerMetricCard extends StatelessWidget {
  const TrainerMetricCard({
    required this.label,
    required this.value,
    required this.icon,
    super.key,
    this.tone = TrainerTone.brand,
    this.caption,
    this.badge,
    this.progress,
    this.emphasized = false,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final TrainerTone tone;
  final String? caption;
  final String? badge;
  final double? progress;
  final bool emphasized;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final colors = p.tone(tone);
    return TrainerPanel(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      borderColor: emphasized ? colors.border : p.border,
      backgroundColor: emphasized
          ? Color.alphaBlend(colors.bg.withValues(alpha: 0.35), p.surface)
          : p.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border),
                ),
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(icon, size: 17, color: colors.fg),
                ),
              ),
              const SizedBox(width: 8),
              if (badge != null)
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TrainerStatusPill(
                      label: badge!,
                      tone: tone,
                      compact: true,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: p.textPrimary,
              fontFeatures: TrainerConsoleFormat.tabularFigures,
              height: 1.1,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: p.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (caption != null) ...[
            const SizedBox(height: 3),
            Text(
              caption!,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11,
                color: p.textTertiary,
                fontFeatures: TrainerConsoleFormat.tabularFigures,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress!.clamp(0.0, 1.0),
                minHeight: 5,
                backgroundColor: p.borderSubtle,
                valueColor: AlwaysStoppedAnimation<Color>(colors.fg),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class TrainerQuickActionTile extends StatelessWidget {
  const TrainerQuickActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    super.key,
    this.tone = TrainerTone.brand,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final TrainerTone tone;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final colors = p.tone(tone);
    return TrainerPanel(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      radius: TrainerConsoleRadii.md,
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.border),
            ),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Icon(icon, size: 17, color: colors.fg),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    color: p.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Icon(LucideIcons.chevronLeft, size: 16, color: p.textTertiary),
        ],
      ),
    );
  }
}

class TrainerResponsiveGrid extends StatelessWidget {
  const TrainerResponsiveGrid({
    required this.children,
    super.key,
    this.minItemWidth = 170,
    this.mobileColumns = 2,
    this.spacing = 12,
    this.runSpacing = 12,
  });

  final List<Widget> children;
  final double minItemWidth;
  final int mobileColumns;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rawWidth = constraints.maxWidth;
        final maxWidth = rawWidth.isFinite && rawWidth > 0
            ? rawWidth
            : MediaQuery.sizeOf(context).width;
        final cols = maxWidth < 600
            ? mobileColumns
            : (maxWidth / (minItemWidth + spacing))
                .floor()
                .clamp(mobileColumns, 4);
        final itemWidth =
            ((maxWidth - spacing * (cols - 1)) / cols).clamp(1.0, maxWidth);
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: children
              .map((child) => SizedBox(width: itemWidth, child: child))
              .toList(),
        );
      },
    );
  }
}

class TrainerFilterOption {
  const TrainerFilterOption({
    required this.value,
    required this.label,
    this.count,
    this.tone = TrainerTone.brand,
  });

  final String value;
  final String label;
  final int? count;
  final TrainerTone tone;
}

class TrainerFilterStrip extends StatelessWidget {
  const TrainerFilterStrip({
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<TrainerFilterOption> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final opt = options[index];
          final active = opt.value == selected;
          final colors = p.tone(opt.tone);
          return Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(99),
            child: InkWell(
              onTap: () => onSelected(opt.value),
              borderRadius: BorderRadius.circular(99),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: active ? colors.bg : p.surface,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: active ? colors.border : p.border,
                    width: active ? 1.2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      opt.label,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        color: active ? colors.fg : p.textSecondary,
                      ),
                    ),
                    if (opt.count != null) ...[
                      const SizedBox(width: 6),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: active
                              ? colors.fg.withValues(alpha: 0.16)
                              : p.surfaceElevated,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          child: Text(
                            TrainerConsoleFormat.count(opt.count!),
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: active ? colors.fg : p.textTertiary,
                              fontFeatures: TrainerConsoleFormat.tabularFigures,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class TrainerAvatar extends StatelessWidget {
  const TrainerAvatar({
    required this.name,
    super.key,
    this.imageUrl,
    this.size = 42,
    this.ringColor,
  });

  final String name;
  final String? imageUrl;
  final double size;
  final Color? ringColor;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'ش';
    if (parts.length == 1) return parts.first.characters.take(2).toString();
    return '${parts.first.characters.first}${parts.last.characters.first}';
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final hasImage = imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        imageUrl!.trim() != 'null';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.accentSoft,
        border: Border.all(
          color: ringColor ?? p.accentBorder,
          width: ringColor != null ? 1.8 : 1.1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: hasImage
          ? CachedNetworkImage(
              imageUrl: imageUrl!.trim(),
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => _initialsWidget(p),
            )
          : _initialsWidget(p),
    );
  }

  Widget _initialsWidget(TrainerConsolePalette p) {
    return Text(
      _initials,
      style: TextStyle(
        fontFamily: AppTheme.fontFamily,
        fontSize: size * 0.34,
        fontWeight: FontWeight.w800,
        color: p.accent,
      ),
    );
  }
}

class TrainerEmptyPanel extends StatelessWidget {
  const TrainerEmptyPanel({
    required this.icon,
    required this.title,
    required this.subtitle,
    super.key,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return TrainerPanel(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: p.accentSoft,
              shape: BoxShape.circle,
              border: Border.all(color: p.accentBorder),
            ),
            child: SizedBox(
              width: 52,
              height: 52,
              child: Icon(icon, size: 24, color: p.accent),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12.5,
              color: p.textSecondary,
              height: 1.5,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class TrainerErrorPanel extends StatelessWidget {
  const TrainerErrorPanel({
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final danger = p.tone(TrainerTone.danger);
    return TrainerPanel(
      borderColor: danger.border,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.triangleAlert, size: 28, color: danger.fg),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.refreshCw, size: 15),
            label: const Text(
              'تلاش مجدد',
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
          ),
        ],
      ),
    );
  }
}

class TrainerSkeletonBox extends StatelessWidget {
  const TrainerSkeletonBox({
    required this.height,
    super.key,
    this.width = double.infinity,
    this.radius = TrainerConsoleRadii.md,
  });

  final double height;
  final double width;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.borderSubtle),
      ),
      child: SizedBox(width: width, height: height),
    );
  }
}
