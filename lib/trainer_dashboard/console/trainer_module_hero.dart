import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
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

/// Unified module header modeled after Niventa's `MgmtModuleHero`.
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
      duration: const Duration(milliseconds: 480),
    );
  }

  @override
  void dispose() {
    _spinController.dispose();
    super.dispose();
  }

  void _triggerRefresh() {
    _spinController.forward(from: 0);
    widget.onRefresh?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final isCompact = MediaQuery.sizeOf(context).width < 520;

    return TrainerPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      radius: TrainerConsoleRadii.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: p.accentBorder),
                ),
                child: SizedBox(
                  width: 42,
                  height: 42,
                  child: Icon(widget.icon, size: 20, color: p.accent),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.title,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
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
                    const SizedBox(height: 3),
                    Text(
                      widget.subtitle,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        color: p.textSecondary,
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
                    color: p.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: _triggerRefresh,
                      borderRadius: BorderRadius.circular(10),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: p.border),
                        ),
                        child: SizedBox(
                          width: 36,
                          height: 36,
                          child: RotationTransition(
                            turns: _spinController,
                            child: Icon(
                              LucideIcons.refreshCw,
                              size: 16,
                              color: p.textSecondary,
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
                _buildPrimaryButton(p, widget.primaryAction!),
              ],
            ],
          ),
          if (isCompact && widget.primaryAction != null) ...[
            const SizedBox(height: 11),
            _buildPrimaryButton(p, widget.primaryAction!, fullWidth: true),
          ],
        ],
      ),
    );
  }

  Widget _buildPrimaryButton(
    TrainerConsolePalette p,
    TrainerHeroAction action, {
    bool fullWidth = false,
  }) {
    final btn = FilledButton.icon(
      onPressed: action.onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: p.accent,
        foregroundColor: p.onAccent,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
      ),
      icon: Icon(action.icon, size: 16),
      label: Text(
        action.label,
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}
