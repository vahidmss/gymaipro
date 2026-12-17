import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_button.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/features/product_experience/recovery/last_night_sleep.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Collects last night's useful sleep hours before recovery metrics.
class LastNightSleepGate extends StatefulWidget {
  const LastNightSleepGate({
    required this.initialHours,
    required this.onSubmit,
    this.isEditing = false,
    this.submitting = false,
    super.key,
  });

  final double initialHours;
  final ValueChanged<double> onSubmit;
  final bool isEditing;
  final bool submitting;

  @override
  State<LastNightSleepGate> createState() => _LastNightSleepGateState();
}

class _LastNightSleepGateState extends State<LastNightSleepGate> {
  late double _hours;

  @override
  void initState() {
    super.initState();
    _hours = LastNightSleep.snap(widget.initialHours);
  }

  @override
  void didUpdateWidget(LastNightSleepGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialHours != widget.initialHours) {
      _hours = LastNightSleep.snap(widget.initialHours);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ListView(
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(GymSpacing.xl),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(LucideIcons.moon, size: 18, color: t.inkAccent),
                  GymSpacing.gapSm,
                  Text(
                    ProductCopy.lastNightSleepTitle,
                    style: GymTypography.heading.copyWith(color: t.textPrimary),
                  ),
                ],
              ),
              GymSpacing.gapMd,
              Text(
                ProductCopy.lastNightSleepGateBody,
                style: GymTypography.body.copyWith(color: t.textSecondary),
              ),
              GymSpacing.gapXxl,
              Center(
                child: Text(
                  LastNightSleep.formatHoursLabel(_hours),
                  style: GymTypography.kpiHero.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: Text(
                  ProductCopy.lastNightSleepRangeHint,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ),
              GymSpacing.gapLg,
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: t.accent,
                  inactiveTrackColor: t.neutralFill,
                  thumbColor: t.accent,
                  overlayColor: t.accentSoft,
                  trackHeight: 4,
                  thumbShape: const RoundSliderThumbShape(),
                ),
                child: Slider(
                  value: _hours,
                  min: LastNightSleep.minHours,
                  max: LastNightSleep.maxHours,
                  divisions: LastNightSleep.sliderDivisions,
                  onChanged: widget.submitting
                      ? null
                      : (value) {
                          setState(() {
                            _hours = LastNightSleep.snap(value);
                          });
                        },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    LastNightSleep.formatHoursLabel(LastNightSleep.minHours),
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                  Text(
                    LastNightSleep.formatHoursLabel(LastNightSleep.maxHours),
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                ],
              ),
              GymSpacing.gapLg,
              Text(
                ProductCopy.lastNightSleepHint,
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
        GymSpacing.gapXl,
        GymButton(
          label: widget.isEditing
              ? ProductCopy.lastNightSleepUpdate
              : ProductCopy.lastNightSleepSubmit,
          onPressed: widget.submitting
              ? null
              : () => widget.onSubmit(_hours),
          loading: widget.submitting,
          fullWidth: true,
        ),
      ],
    );
  }
}
