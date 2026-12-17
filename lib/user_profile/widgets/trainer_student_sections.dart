import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// خلاصهٔ عملی شاگرد برای مربی — بدون متریک‌های گیمیفیکیشن مبهم.
class TrainerStudentOverviewCard extends StatelessWidget {
  const TrainerStudentOverviewCard({
    required this.activePrograms,
    required this.totalWorkouts,
    required this.totalMeals,
    required this.currentStreak,
    this.height,
    this.weight,
    this.fitnessGoals,
    this.lastLoginLabel,
    super.key,
  });

  final int activePrograms;
  final int totalWorkouts;
  final int totalMeals;
  final int currentStreak;
  final String? height;
  final String? weight;
  final String? fitnessGoals;
  final String? lastLoginLabel;

  bool get _hasProfileFacts =>
      (height != null && height!.isNotEmpty) ||
      (weight != null && weight!.isNotEmpty) ||
      (fitnessGoals != null && fitnessGoals!.isNotEmpty);

  bool get _hasAnyActivity =>
      activePrograms > 0 ||
      totalWorkouts > 0 ||
      totalMeals > 0 ||
      currentStreak > 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: double.infinity,
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'پرونده شاگرد',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          if (_hasProfileFacts) ...[
            const SizedBox(height: GymSpacing.lg),
            _ProfileFactGrid(
              height: height,
              weight: weight,
              fitnessGoals: fitnessGoals,
            ),
          ],
          const SizedBox(height: GymSpacing.lg),
          Text(
            'ثبت فعالیت',
            style: GymTypography.metaStrong.copyWith(color: t.textSecondary),
          ),
          const SizedBox(height: GymSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _ActivityStat(
                  label: 'برنامه فعال',
                  value: GymNumbers.integer(activePrograms),
                  icon: LucideIcons.clipboardList,
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: _ActivityStat(
                  label: 'تمرین ثبت‌شده',
                  value: GymNumbers.integer(totalWorkouts),
                  icon: LucideIcons.dumbbell,
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: _ActivityStat(
                  label: 'وعده ثبت‌شده',
                  value: GymNumbers.integer(totalMeals),
                  icon: LucideIcons.utensils,
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.md),
          _EngagementRow(
            currentStreak: currentStreak,
            lastLoginLabel: lastLoginLabel,
          ),
          if (!_hasProfileFacts && !_hasAnyActivity) ...[
            const SizedBox(height: GymSpacing.md),
            Text(
              'هنوز اطلاعات یا فعالیت ثبت‌شده‌ای برای این شاگرد دیده نمی‌شود.',
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProfileFactGrid extends StatelessWidget {
  const _ProfileFactGrid({
    this.height,
    this.weight,
    this.fitnessGoals,
  });

  final String? height;
  final String? weight;
  final String? fitnessGoals;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (height != null || weight != null)
          Row(
            children: [
              if (height != null)
                Expanded(
                  child: _ProfileFactTile(
                    label: 'قد',
                    value: height!,
                    icon: LucideIcons.ruler,
                  ),
                ),
              if (height != null && weight != null)
                const SizedBox(width: GymSpacing.sm),
              if (weight != null)
                Expanded(
                  child: _ProfileFactTile(
                    label: 'وزن',
                    value: weight!,
                    icon: LucideIcons.scale,
                  ),
                ),
            ],
          ),
        if (fitnessGoals != null && fitnessGoals!.isNotEmpty) ...[
          if (height != null || weight != null)
            const SizedBox(height: GymSpacing.sm),
          _ProfileFactTile(
            label: 'هدف',
            value: fitnessGoals!,
            icon: LucideIcons.target,
            fullWidth: true,
          ),
        ],
      ],
    );
  }
}

class _ProfileFactTile extends StatelessWidget {
  const _ProfileFactTile({
    required this.label,
    required this.value,
    required this.icon,
    this.fullWidth = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(
        horizontal: GymSpacing.md,
        vertical: GymSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: t.inkAccent),
          const SizedBox(width: GymSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  GymNumbers.digits(value),
                  style: GymTypography.bodyStrong.tabular.copyWith(
                    color: t.textPrimary,
                  ),
                  maxLines: fullWidth ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityStat extends StatelessWidget {
  const _ActivityStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: GymSpacing.md,
        horizontal: GymSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        children: [
          Icon(icon, size: 17, color: t.inkAccent),
          const SizedBox(height: GymSpacing.xs + 2),
          Text(
            value,
            style: GymTypography.heading.tabular.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _EngagementRow extends StatelessWidget {
  const _EngagementRow({
    required this.currentStreak,
    this.lastLoginLabel,
  });

  final int currentStreak;
  final String? lastLoginLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final streakText = currentStreak > 0
        ? '${GymNumbers.integer(currentStreak)} روز پشت‌سرهم'
        : 'بدون پیوستگی فعلی';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: GymSpacing.md,
        vertical: GymSpacing.md,
      ),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.flame, size: 18, color: t.warning.fg),
          const SizedBox(width: GymSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'پیوستگی',
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  streakText,
                  style: GymTypography.metaStrong.tabular.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (lastLoginLabel != null && lastLoginLabel!.isNotEmpty) ...[
            Container(width: 1, height: 32, color: t.border),
            const SizedBox(width: GymSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'آخرین ورود',
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    GymNumbers.digits(lastLoginLabel!),
                    style: GymTypography.metaStrong.tabular.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// کارت اطلاعات محرمانه — فشرده وقتی قفل است، غنی وقتی تایید شده.
class TrainerConfidentialSection extends StatelessWidget {
  const TrainerConfidentialSection({
    required this.hasConsented,
    this.confidentialData,
    super.key,
  });

  final bool hasConsented;
  final Map<String, dynamic>? confidentialData;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final prefs =
        (confidentialData?['lifestyle_preferences'] as Map<String, dynamic>?) ??
        {};

    return Container(
      width: double.infinity,
      padding: GymSpacing.card,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(
          color: hasConsented ? t.accentBorder : t.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hasConsented ? t.accentSoft : t.neutralFill,
                  borderRadius: GymRadius.radiusSm,
                  border: Border.all(
                    color: hasConsented ? t.accentBorder : t.borderSubtle,
                  ),
                ),
                child: Icon(
                  hasConsented ? LucideIcons.shieldCheck : LucideIcons.shield,
                  color: hasConsented ? t.inkAccent : t.textSecondary,
                  size: 20,
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'اطلاعات محرمانه',
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasConsented
                          ? 'با تایید شاگرد · فعال'
                          : 'در انتظار تایید شاگرد',
                      style: GymTypography.metaStrong.copyWith(
                        color: hasConsented ? t.success.fg : t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!hasConsented) ...[
            const SizedBox(height: GymSpacing.md),
            Text(
              'سلامت، دارو، آلرژی و جزئیات سبک زندگی بعد از تایید شاگرد اینجا نمایش داده می‌شود.',
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
          ] else ...[
            const SizedBox(height: GymSpacing.lg),
            _ConfidentialGroup(
              icon: LucideIcons.heart,
              title: 'سلامت',
              entries: [
                _entry('شرایط پزشکی', prefs['medical_conditions']),
                _entry('داروها', prefs['medications']),
                _entry('آلرژی‌ها', prefs['allergies']),
                _entry('تماس اضطراری', prefs['emergency_contact']),
                _entry('یادداشت', prefs['health_notes']),
              ],
            ),
            const SizedBox(height: GymSpacing.md),
            _ConfidentialGroup(
              icon: LucideIcons.target,
              title: 'اهداف',
              entries: [
                _entry('اهداف اصلی', prefs['primary_goals']),
                _entry('اهداف فرعی', prefs['secondary_goals']),
                _entry('وزن هدف', prefs['target_weight']),
                _entry('چربی هدف', prefs['target_body_fat']),
                _entry('انگیزه', prefs['motivation']),
              ],
            ),
            const SizedBox(height: GymSpacing.md),
            _ConfidentialGroup(
              icon: LucideIcons.moon,
              title: 'سبک زندگی',
              entries: [
                _entry('خواب', prefs['sleep_pattern']),
                _entry('شرایط زندگی', prefs['life_conditions']),
                _entry('ترجیحات غذایی', prefs['food_preferences']),
                _entry('سایر', prefs['additional_info']),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static MapEntry<String, String>? _entry(String label, dynamic value) {
    final text = _formatValue(value);
    if (text.isEmpty) return null;
    return MapEntry(label, text);
  }

  static String _formatValue(dynamic value) {
    if (value == null) return '';
    if (value is List) {
      return value
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .join('، ');
    }
    return value.toString().trim();
  }
}

class _ConfidentialGroup extends StatelessWidget {
  const _ConfidentialGroup({
    required this.icon,
    required this.title,
    required this.entries,
  });

  final IconData icon;
  final String title;
  final List<MapEntry<String, String>?> entries;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final visible = entries.whereType<MapEntry<String, String>>().toList();

    if (visible.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(GymSpacing.md),
        decoration: BoxDecoration(
          color: t.neutralFill,
          borderRadius: GymRadius.radiusSm,
          border: Border.all(color: t.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: t.inkAccent),
            const SizedBox(width: GymSpacing.sm),
            Expanded(
              child: Text(
                '$title — ثبت نشده',
                style: GymTypography.meta.copyWith(color: t.textSecondary),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(GymSpacing.lg),
      decoration: BoxDecoration(
        color: t.neutralFill,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: t.inkAccent),
              const SizedBox(width: GymSpacing.sm),
              Text(
                title,
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.md),
          ...visible.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: GymSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 100,
                    child: Text(
                      e.key,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: GymSpacing.sm),
                  Expanded(
                    child: Text(
                      GymNumbers.digits(e.value),
                      style: GymTypography.meta.tabular.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
