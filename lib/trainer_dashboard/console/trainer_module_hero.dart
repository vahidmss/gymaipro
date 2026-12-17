import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TrainerHeroAction {
  const TrainerHeroAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
}

/// Clean borderless typographic page header for Trainer Console modules.
class TrainerModuleHero extends StatefulWidget {
  const TrainerModuleHero({
    required this.title,
    required this.subtitle,
    required this.icon,
    super.key,
    this.badgeLabel,
    this.badgeTone = TrainerTone.brand,
    this.onRefresh,
    this.primaryAction,
    this.secondaryAction,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? badgeLabel;
  final TrainerTone badgeTone;
  final VoidCallback? onRefresh;
  final TrainerHeroAction? primaryAction;
  final Widget? secondaryAction;

  @override
  State<TrainerModuleHero> createState() => _TrainerModuleHeroState();
}

class _TrainerModuleHeroState extends State<TrainerModuleHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spinController;

  @override
  void initState() {
    super.initState();
    _spinController = AnimationController(
      vsync: this,
      duration: GymMotion.emphasizedDuration,
    );
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _triggerRefresh() {
    if (!GymMotion.reduceMotion(context)) {
      _spinController.forward(from: 0);
    }
    widget.onRefresh?.call();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isCompact = MediaQuery.sizeOf(context).width < 520;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(widget.icon, size: 18, color: t.inkAccent),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            widget.title,
                            style: GymTypography.heading.copyWith(
                              color: t.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.badgeLabel != null) ...[
                          const SizedBox(width: 8),
                          TrainerStatusPill(
                            label: widget.badgeLabel!,
                            tone: widget.badgeTone,
                            compact: true,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.subtitle,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (widget.secondaryAction != null) ...[
                const SizedBox(width: 8),
                widget.secondaryAction!,
              ],
              if (widget.onRefresh != null) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'به‌روزرسانی',
                  child: Material(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: _triggerRefresh,
                      borderRadius: BorderRadius.circular(10),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: t.border),
                        ),
                        child: SizedBox(
                          width: 38,
                          height: 38,
                          child: RotationTransition(
                            turns: _spinController,
                            child: Icon(
                              LucideIcons.refreshCw,
                              size: 16,
                              color: t.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              if (!isCompact && widget.primaryAction != null) ...[
                const SizedBox(width: 8),
                _buildPrimaryButton(t, widget.primaryAction!),
              ],
            ],
          ),
          if (isCompact && widget.primaryAction != null) ...[
            const SizedBox(height: 12),
            _buildPrimaryButton(t, widget.primaryAction!, fullWidth: true),
          ],
          const SizedBox(height: 10),
          Divider(height: 1, color: t.borderSubtle),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton(
    GymTokens t,
    TrainerHeroAction action, {
    bool fullWidth = false,
  }) {
    final btn = FilledButton.icon(
      onPressed: action.onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: t.accent,
        foregroundColor: t.onAccent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
        textStyle: GymTypography.metaStrong,
      ),
      icon: Icon(action.icon, size: 16),
      label: Text(action.label),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}
