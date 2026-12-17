import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_button.dart';
import 'package:gymaipro/design_system/components/gym_progress_ring.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach/presentation/state/coach_home_state.dart';
import 'package:gymaipro/features/coach/presentation/widgets/coach_presence_core.dart';
import 'package:gymaipro/features/product_experience/domain/coach_observation.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CoachMessageCard extends StatelessWidget {
  const CoachMessageCard({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.accentBorder.withValues(alpha: 0.7)),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const CoachPresenceCore(size: 38, compact: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'پیام مربی',
                  style: GymTypography.metaStrong.copyWith(
                    fontSize: 12.5,
                    color: t.inkAccent,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: GymTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                    height: 1.55,
                  ),
                  textDirection: TextDirection.rtl,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CoachPrimaryStartButton extends StatelessWidget {
  const CoachPrimaryStartButton({
    required this.onPressed,
    this.label = ProductCopy.goToTodayWorkout,
    this.icon = LucideIcons.calendarDays,
    super.key,
  });

  final VoidCallback onPressed;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return GymButton(
      label: label,
      icon: icon,
      fullWidth: true,
      onPressed: onPressed,
    );
  }
}

/// مانیتور آمادگی، ریکاوری، خستگی و خواب — حلقه طلایی آمادگی (WHOOP) + ۳ نوار زنده.
class CoachStatusMonitor extends StatelessWidget {
  const CoachStatusMonitor({required this.recovery, super.key});

  final CoachRecoverySnapshot recovery;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (recovery.readiness <= 0 &&
        recovery.recovery <= 0 &&
        recovery.fatigue <= 0 &&
        recovery.sleep <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.borderSubtle),
        ),
        child: Row(
          textDirection: TextDirection.rtl,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: t.accentBorder),
              ),
              child: Icon(
                LucideIcons.activity,
                size: 18,
                color: t.inkAccent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'هنوز داده ریکاوری ثبت نشده. بعد از اولین جلسه تمرین، آمادگی و خستگی اینجا دیده می‌شود.',
                style: GymTypography.meta.copyWith(
                  color: t.textSecondary,
                  height: 1.5,
                ),
                textDirection: TextDirection.rtl,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            textDirection: TextDirection.rtl,
            children: <Widget>[
              Icon(LucideIcons.activity, size: 17, color: t.inkAccent),
              const SizedBox(width: 7),
              Text(
                ProductCopy.coachMonitorTitle,
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            textDirection: TextDirection.rtl,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              if (recovery.readiness > 0) ...<Widget>[
                _ReadinessGauge(readiness: recovery.readiness),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Column(
                  children: <Widget>[
                    _MetricBar(
                      label: 'ریکاوری',
                      value: recovery.recovery,
                      color: t.protein,
                    ),
                    const SizedBox(height: 12),
                    _MetricBar(
                      label: 'خستگی',
                      value: recovery.fatigue,
                      color: t.fat,
                    ),
                    const SizedBox(height: 12),
                    _MetricBar(
                      label: 'خواب',
                      value: recovery.sleep,
                      color: t.carbs,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReadinessGauge extends StatelessWidget {
  const _ReadinessGauge({required this.readiness});

  final int readiness;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final progress = (readiness.clamp(0, 100)) / 100;

    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          GymProgressRing(
            value: progress,
            size: 96,
            strokeWidth: 8.5,
            color: t.accent,
            trackColor: t.neutralFill,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$readiness٪',
                style: GymTypography.heading.tabular.copyWith(
                  fontSize: 21,
                  height: 1.1,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'آمادگی',
                style: GymTypography.consoleDenseStrong.copyWith(
                  fontSize: 11.5,
                  color: t.inkAccent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricBar extends StatelessWidget {
  const _MetricBar({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final progress = (value.clamp(0, 100)) / 100;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          textDirection: TextDirection.rtl,
          children: <Widget>[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: GymTypography.metaStrong.copyWith(
                fontSize: 12.5,
                color: t.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              value > 0 ? '${GymNumbers.integer(value)}٪' : '—',
              style: GymTypography.metaStrong.tabular.copyWith(
                fontSize: 12.5,
                color: t.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value > 0 ? progress : 0,
            minHeight: 5.5,
            backgroundColor: t.neutralFill,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class CoachTipCard extends StatelessWidget {
  const CoachTipCard({
    required this.title,
    required this.body,
    this.icon = LucideIcons.lightbulb,
    super.key,
  });

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: t.inkAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.inkAccent,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  body,
                  style: GymTypography.body.copyWith(
                    fontSize: 14,
                    height: 1.55,
                    color: t.textPrimary,
                  ),
                  textDirection: TextDirection.rtl,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CoachGuideChip {
  const CoachGuideChip({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class CoachGuideChips extends StatelessWidget {
  const CoachGuideChips({required this.chips, super.key});

  final List<CoachGuideChip> chips;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          ProductCopy.coachGuideTitle,
          style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: GymSpacing.sm,
          runSpacing: GymSpacing.sm,
          children: chips.map((chip) {
            return Material(
              color: t.surface,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: chip.onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: t.accentBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    textDirection: TextDirection.rtl,
                    children: <Widget>[
                      Icon(chip.icon, size: 15, color: t.inkAccent),
                      const SizedBox(width: 7),
                      Text(
                        chip.label,
                        style: GymTypography.metaStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class CoachQuickTool {
  const CoachQuickTool({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class CoachQuickToolsRow extends StatelessWidget {
  const CoachQuickToolsRow({required this.tools, super.key});

  final List<CoachQuickTool> tools;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          ProductCopy.quickTools,
          style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 10),
        Row(
          textDirection: TextDirection.rtl,
          children: <Widget>[
            for (var i = 0; i < tools.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _QuickToolTile(tool: tools[i])),
            ],
          ],
        ),
      ],
    );
  }
}

class _QuickToolTile extends StatelessWidget {
  const _QuickToolTile({required this.tool});

  final CoachQuickTool tool;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: tool.onTap,
        child: Container(
          height: 92,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.borderSubtle),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.accentSoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.accentBorder),
                ),
                child: Icon(tool.icon, size: 20, color: t.inkAccent),
              ),
              const SizedBox(height: 8),
              Text(
                tool.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CoachObservationsCard extends StatelessWidget {
  const CoachObservationsCard({
    required this.observations,
    super.key,
  });

  final List<CoachObservation> observations;

  @override
  Widget build(BuildContext context) {
    if (observations.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            textDirection: TextDirection.rtl,
            children: <Widget>[
              Icon(LucideIcons.eye, size: 17, color: t.inkAccent),
              const SizedBox(width: 7),
              Text(
                ProductCopy.coachObservationsTitle,
                style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < observations.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            Text(
              '• [${observations[i].severityLabel}] ${observations[i].message}',
              style: GymTypography.meta.copyWith(
                height: 1.45,
                color: t.textSecondary,
              ),
              textDirection: TextDirection.rtl,
            ),
          ],
        ],
      ),
    );
  }
}
