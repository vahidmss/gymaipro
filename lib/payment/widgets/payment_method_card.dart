import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class PaymentMethodCard extends StatelessWidget {
  const PaymentMethodCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
    super.key,
    this.isEnabled = true,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final bool isEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dur = GymMotion.durationOf(context, GymMotion.interactive);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isEnabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: dur,
          curve: GymMotion.curveOf(context),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? t.accentSoft : t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? t.accentBorder
                  : isEnabled
                  ? t.border
                  : t.borderSubtle,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isSelected ? t.accent : t.neutralFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: isSelected
                      ? t.onAccent
                      : isEnabled
                      ? t.textPrimary
                      : t.textDisabled,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GymTypography.bodyStrong.copyWith(
                        color: isEnabled ? t.textPrimary : t.textDisabled,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: GymTypography.meta.tabular.copyWith(
                        color: isEnabled ? t.textSecondary : t.textDisabled,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isSelected ? LucideIcons.circleCheck : LucideIcons.circle,
                color: isSelected ? t.inkAccent : t.border,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
