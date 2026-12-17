import 'package:flutter/material.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/fitness_calculator.dart';
import 'package:gymaipro/services/weekly_weight_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// آمار بدن — نوار ۳ستونه خط‌کش‌دار با اعداد فارسی جدولی و بدون متن زیر ۱۳px.
class DashboardStatsStrip extends StatefulWidget {
  const DashboardStatsStrip({required this.profileData, super.key});

  final Map<String, dynamic> profileData;

  @override
  State<DashboardStatsStrip> createState() => _DashboardStatsStripState();
}

class _DashboardStatsStripState extends State<DashboardStatsStrip> {
  double? _latestWeight;
  final DashboardCacheService _cacheService = DashboardCacheService();

  @override
  void initState() {
    super.initState();
    _loadLatestWeight();
  }

  @override
  void didUpdateWidget(DashboardStatsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileData != widget.profileData) {
      _loadLatestWeight();
    }
  }

  Future<void> _loadLatestWeight() async {
    try {
      final cachedWeight = _cacheService.getLatestWeight();
      if (cachedWeight != null) {
        if (mounted) setState(() => _latestWeight = cachedWeight);
        return;
      }

      final history = _cacheService.getWeightHistory();
      if (history != null && history.isNotEmpty) {
        final latest = history.last['weight'];
        if (latest is num) {
          final value = latest.toDouble();
          _cacheService.setLatestWeight(value);
          if (mounted) setState(() => _latestWeight = value);
          return;
        }
      }

      final user = GymBackend.instance.client.auth.currentUser;
      if (user != null) {
        final latestWeight = await WeeklyWeightService.getLatestWeight(user.id);
        if (latestWeight != null) {
          _cacheService.setLatestWeight(latestWeight);
        }
        if (mounted) setState(() => _latestWeight = latestWeight);
      }
    } catch (_) {}
  }

  static String _bmiLabel(String category) {
    return switch (category) {
      'Underweight' => 'کم‌وزن',
      'Normal' => 'طبیعی',
      'Overweight' => 'بالای طبیعی',
      'Obese' => 'نیاز به توجه',
      _ => category,
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final m = _computeMetrics();

    final items = <_StatCell>[
      _StatCell(
        label: 'وزن (ک‌گ)',
        value: m.weight > 0 ? GymNumbers.decimal(m.weight) : 'ثبت نشده',
      ),
      _StatCell(
        label: m.bmi > 0 ? 'شاخص · ${_bmiLabel(m.bmiCategory)}' : 'شاخص توده',
        value: m.bmi > 0 ? GymNumbers.decimal(m.bmi) : 'ثبت نشده',
      ),
      _StatCell(
        label: 'نیاز روزانه',
        value: m.tdee > 0 ? GymNumbers.integer(m.tdee) : 'ثبت نشده',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          textDirection: TextDirection.rtl,
          children: [
            Expanded(
              child: Text(
                'وضعیت بدن',
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
            ),
            InkWell(
              onTap: () => Navigator.pushNamed(context, '/profile'),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  textDirection: TextDirection.rtl,
                  children: [
                    Text(
                      'جزئیات',
                      style: GymTypography.metaStrong.copyWith(
                        color: t.inkAccent,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      LucideIcons.chevronLeft,
                      size: 15,
                      color: t.inkAccent,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: t.borderSubtle),
              bottom: BorderSide(color: t.borderSubtle),
            ),
          ),
          child: _StatRow(left: items[0], middle: items[1], right: items[2]),
        ),
      ],
    );
  }

  _BodyMetrics _computeMetrics() {
    final height =
        double.tryParse(widget.profileData['height']?.toString() ?? '') ?? 0;
    final weight =
        _latestWeight ??
        double.tryParse(widget.profileData['weight']?.toString() ?? '') ??
        0;
    final arm =
        double.tryParse(
          widget.profileData['arm_circumference']?.toString() ?? '',
        ) ??
        0;
    final chest =
        double.tryParse(
          widget.profileData['chest_circumference']?.toString() ?? '',
        ) ??
        0;
    final waist =
        double.tryParse(
          widget.profileData['waist_circumference']?.toString() ?? '',
        ) ??
        0;
    final hip =
        double.tryParse(
          widget.profileData['hip_circumference']?.toString() ?? '',
        ) ??
        0;

    var age = 25;
    final birthDateStr = widget.profileData['birth_date'] as String?;
    if (birthDateStr != null && birthDateStr.isNotEmpty) {
      try {
        final birthDate = DateTime.parse(birthDateStr);
        final now = DateTime.now();
        age = now.year - birthDate.year;
        if (now.month < birthDate.month ||
            (now.month == birthDate.month && now.day < birthDate.day)) {
          age--;
        }
      } catch (_) {}
    }

    final isMale = (widget.profileData['gender'] as String? ?? 'male') == 'male';
    final bmi = height > 0 && weight > 0
        ? FitnessCalculator.calculateBMI(weight, height)
        : 0.0;
    final bmiCategory = bmi > 0 ? FitnessCalculator.getBMICategory(bmi) : '';
    final bodyFat = height > 0 && weight > 0 && waist > 0
        ? FitnessCalculator.calculateBodyFatPercentage(
            waist,
            arm > 0 ? arm * 0.9 : 35,
            height,
            isMale,
            hip > 0 ? hip : (chest > 0 ? chest * 0.95 : 95),
          )
        : 0.0;
    final bmr = height > 0 && weight > 0
        ? FitnessCalculator.calculateBMR(weight, height, age, isMale)
        : 0.0;

    var tdee = 0.0;
    if (bmr > 0) {
      final activityLevelStr =
          (widget.profileData['activity_level'] as String?) ?? 'moderate';
      tdee = FitnessCalculator.calculateTDEE(
        bmr,
        activityLevelStr.toActivityLevel(),
      );
    }

    return _BodyMetrics(
      height: height,
      weight: weight,
      bmi: bmi,
      bmiCategory: bmiCategory,
      bodyFat: bodyFat,
      bmr: bmr,
      tdee: tdee,
    );
  }
}

class _BodyMetrics {
  const _BodyMetrics({
    required this.height,
    required this.weight,
    required this.bmi,
    required this.bmiCategory,
    required this.bodyFat,
    required this.bmr,
    required this.tdee,
  });

  final double height;
  final double weight;
  final double bmi;
  final String bmiCategory;
  final double bodyFat;
  final double bmr;
  final double tdee;
}

class _StatCell {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.left,
    required this.middle,
    required this.right,
  });

  final _StatCell left;
  final _StatCell middle;
  final _StatCell right;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IntrinsicHeight(
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Expanded(child: _StatCellView(cell: left)),
          VerticalDivider(width: 1, thickness: 1, color: t.borderSubtle),
          Expanded(child: _StatCellView(cell: middle)),
          VerticalDivider(width: 1, thickness: 1, color: t.borderSubtle),
          Expanded(child: _StatCellView(cell: right)),
        ],
      ),
    );
  }
}

class _StatCellView extends StatelessWidget {
  const _StatCellView({required this.cell});

  final _StatCell cell;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isEmpty = cell.value == 'ثبت نشده';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            cell.value,
            style:
                (isEmpty
                        ? GymTypography.meta
                        : GymTypography.heading.tabular.copyWith(fontSize: 21))
                    .copyWith(color: isEmpty ? t.textTertiary : t.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            cell.label,
            style: GymTypography.meta.copyWith(
              fontSize: 12.5,
              color: t.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
