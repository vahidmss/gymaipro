import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum PurchaseSuccessVariant { trainer, coachAi }

class PurchaseSuccessDialog extends StatelessWidget {
  const PurchaseSuccessDialog({
    required this.serviceName,
    required this.trainerName,
    required this.onViewPrograms,
    this.variant = PurchaseSuccessVariant.trainer,
    super.key,
  });

  final String serviceName;
  final String trainerName;
  final VoidCallback onViewPrograms;
  final PurchaseSuccessVariant variant;

  static Future<void> show(
    BuildContext context, {
    required String serviceName,
    required String trainerName,
    required VoidCallback onViewPrograms,
    PurchaseSuccessVariant variant = PurchaseSuccessVariant.trainer,
  }) {
    HapticFeedback.lightImpact();
    final dur = GymMotion.durationOf(context, GymMotion.emphasizedDuration);
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'dismiss',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: dur,
      pageBuilder: (ctx, anim1, anim2) {
        return PurchaseSuccessDialog(
          serviceName: serviceName,
          trainerName: trainerName,
          onViewPrograms: onViewPrograms,
          variant: variant,
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        if (GymMotion.reduceMotion(ctx)) return child;
        final curved = CurvedAnimation(parent: anim1, curve: GymMotion.curve);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isCoachAi = variant == PurchaseSuccessVariant.coachAi;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 420, maxHeight: maxHeight),
          child: Material(
            color: t.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: t.border),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: t.success.bg,
                          border: Border.all(color: t.success.border),
                        ),
                        child: Icon(
                          LucideIcons.circleCheck,
                          color: t.success.fg,
                          size: 30,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isCoachAi ? 'پرداخت شما ثبت شد' : 'درخواست شما ثبت شد',
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isCoachAi
                          ? 'پرسش‌ها را تکمیل کنید و ساخت برنامه را بزنید. اعتبار دوره از لحظه آماده شدن برنامه آغاز می‌شود.'
                          : 'درخواست $serviceName با موفقیت ثبت شد. مربی $trainerName به‌زودی برنامه شما را آماده می‌کند.',
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: t.borderSubtle,
                      ),
                    ),
                    _StepItem(
                      icon: LucideIcons.circleCheck,
                      title: 'پرداخت موفق',
                      subtitle: 'پرداخت شما با موفقیت ثبت شد.',
                      tone: _StepTone.done,
                    ),
                    const SizedBox(height: 12),
                    _StepItem(
                      icon: LucideIcons.clock,
                      title: isCoachAi
                          ? 'ساخت برنامه هوشمند'
                          : 'آماده‌سازی توسط مربی',
                      subtitle: isCoachAi
                          ? 'پس از تکمیل اطلاعات، برنامه اختصاصی شما ساخته می‌شود.'
                          : 'مربی در حال طراحی برنامه متناسب با شرایط شماست.',
                      tone: _StepTone.active,
                    ),
                    const SizedBox(height: 12),
                    _StepItem(
                      icon: LucideIcons.dumbbell,
                      title: 'شروع تمرین',
                      subtitle:
                          'پس از آماده‌سازی، برنامه در بخش برنامه‌های شما فعال می‌شود.',
                      tone: _StepTone.pending,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Divider(
                        height: 1,
                        thickness: 1,
                        color: t.borderSubtle,
                      ),
                    ),
                    _DetailRow(label: 'خدمت', value: serviceName),
                    if (!isCoachAi && trainerName.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      _DetailRow(label: 'مربی', value: trainerName),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          onViewPrograms();
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: t.accent,
                          foregroundColor: t.onAccent,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: GymTypography.control,
                        ),
                        child: Text(
                          isCoachAi ? 'ادامه و ساخت برنامه' : 'مشاهده برنامه‌ها',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 42,
                      child: TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(
                          'بستن',
                          style: GymTypography.metaStrong.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _StepTone { done, active, pending }

class _StepItem extends StatelessWidget {
  const _StepItem({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.tone,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final _StepTone tone;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final fg = switch (tone) {
      _StepTone.done => t.success.fg,
      _StepTone.active => t.inkAccent,
      _StepTone.pending => t.textTertiary,
    };
    final bg = switch (tone) {
      _StepTone.done => t.success.bg,
      _StepTone.active => t.accentSoft,
      _StepTone.pending => t.neutralFill,
    };

    return Row(
      textDirection: TextDirection.rtl,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(shape: BoxShape.circle, color: bg),
          child: Icon(icon, size: 15, color: fg),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GymTypography.metaStrong.copyWith(
                  color: tone == _StepTone.pending
                      ? t.textSecondary
                      : t.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      textDirection: TextDirection.rtl,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GymTypography.meta.copyWith(color: t.textSecondary),
        ),
        Flexible(
          child: Text(
            value,
            style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
