import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach/presentation/screens/coach_home_screen.dart';
import 'package:gymaipro/meal_log/screens/meal_log_screen.dart';
import 'package:gymaipro/meal_log/services/meal_log_service.dart';
import 'package:gymaipro/meal_log/utils/meal_log_utils.dart';
import 'package:gymaipro/meal_log/utils/meal_nutrition_targets.dart';
import 'package:gymaipro/services/food_service.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// خلاصه‌ی تغذیه روزانه برای نمایش زنده روی کارت کالری و ماکرو.
@immutable
class DashboardNutritionSnapshot {
  const DashboardNutritionSnapshot({
    required this.consumed,
    required this.target,
    required this.protein,
    required this.proteinTarget,
    required this.carbs,
    required this.carbsTarget,
    required this.fat,
    required this.fatTarget,
    required this.statusLine,
  });

  final int consumed;
  final int target;
  final int protein;
  final int proteinTarget;
  final int carbs;
  final int carbsTarget;
  final int fat;
  final int fatTarget;
  final String statusLine;
}

/// کارت تله‌متری زنده تغذیه امروز: حلقه طلایی کالری + ۳ نوار واقعی ماکرو (پروتئین، کربوهیدرات، چربی).
class DashboardCalorieHero extends StatefulWidget {
  const DashboardCalorieHero({this.initialSnapshot, super.key});

  final DashboardNutritionSnapshot? initialSnapshot;

  @override
  State<DashboardCalorieHero> createState() => _DashboardCalorieHeroState();
}

class _DashboardCalorieHeroState extends State<DashboardCalorieHero> {
  bool _busy = false;
  bool _loadingStats = true;
  int _consumed = 0;
  int _target = 2000;
  int _protein = 0;
  int _proteinTarget = 120;
  int _carbs = 0;
  int _carbsTarget = 250;
  int _fat = 0;
  int _fatTarget = 65;
  String _statusLine = 'اولین وعده امروز را ثبت کنید';

  @override
  void initState() {
    super.initState();
    final seeded = widget.initialSnapshot;
    if (seeded != null) {
      _applySnapshot(seeded);
    } else {
      unawaited(_loadCalorieSummary());
    }
  }

  void _applySnapshot(DashboardNutritionSnapshot snap) {
    _consumed = snap.consumed;
    _target = snap.target;
    _protein = snap.protein;
    _proteinTarget = snap.proteinTarget;
    _carbs = snap.carbs;
    _carbsTarget = snap.carbsTarget;
    _fat = snap.fat;
    _fatTarget = snap.fatTarget;
    _statusLine = snap.statusLine;
    _loadingStats = false;
  }

  Future<void> _loadCalorieSummary() async {
    try {
      final cache = DashboardCacheService();
      final profile = Map<String, dynamic>.from(
        cache.getProfileData() ?? const <String, dynamic>{},
      );
      final latestWeight = cache.getLatestWeight();
      if (latestWeight != null) {
        profile['latest_weight'] = latestWeight;
      }

      final targets = MealNutritionTargets.fromProfile(
        profile.isEmpty ? null : profile,
      );
      final target = targets.calorieTarget.round();
      final proteinTarget = targets.proteinTarget.round();
      final carbsTarget = targets.carbsTarget.round();
      final fatTarget = targets.fatTarget.round();

      final log = await MealLogService().getLogForDate(DateTime.now());
      if (!mounted) return;

      if (log == null || log.meals.every((m) => m.foods.isEmpty)) {
        setState(() {
          _consumed = 0;
          _target = target;
          _protein = 0;
          _proteinTarget = proteinTarget;
          _carbs = 0;
          _carbsTarget = carbsTarget;
          _fat = 0;
          _fatTarget = fatTarget;
          _statusLine = 'اولین وعده امروز را ثبت کنید';
          _loadingStats = false;
        });
        return;
      }

      var foods = cache.getFoods();
      foods ??= await FoodService().getFoodsFromCache();
      foods ??= await FoodService().getFoods();

      final totals = MealLogUtils.calculateTotals(log.meals, foods);
      final consumed = (totals['calories'] ?? 0).round();
      final protein = (totals['protein'] ?? 0).round();
      final carbs = (totals['carbs'] ?? 0).round();
      final fat = (totals['fat'] ?? 0).round();
      final remaining = target - consumed;

      if (!mounted) return;
      setState(() {
        _consumed = consumed;
        _target = target;
        _protein = protein;
        _proteinTarget = proteinTarget;
        _carbs = carbs;
        _carbsTarget = carbsTarget;
        _fat = fat;
        _fatTarget = fatTarget;
        final hasGoal = targets.hasActiveGoal;
        final goalLabel = hasGoal ? 'سقف امروز' : 'نیاز روزانه';
        if (remaining > 40) {
          _statusLine =
              '${GymNumbers.integer(remaining)} کالری تا $goalLabel باقی‌مانده';
        } else if (remaining > 0) {
          _statusLine =
              'نزدیک به $goalLabel · ${GymNumbers.integer(remaining)} کالری';
        } else if (remaining == 0) {
          _statusLine = 'دقیقاً مطابق با $goalLabel';
        } else {
          _statusLine =
              '${GymNumbers.integer(-remaining)} کالری بیشتر از $goalLabel';
        }
        _loadingStats = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusLine = 'بارگذاری کالری ناموفق بود — لمس برای تلاش مجدد';
        _loadingStats = false;
      });
    }
  }

  Future<void> _open() async {
    if (_busy) return;
    WidgetSafetyUtils.safeSetState(this, () => _busy = true);
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const FoodLogScreen()),
    );
    if (!mounted) return;
    WidgetSafetyUtils.safeSetState(this, () => _busy = false);
    if (widget.initialSnapshot == null) {
      unawaited(_loadCalorieSummary());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final hasTarget = _target > 0;
    final ratio = hasTarget ? (_consumed / _target).clamp(0.0, 1.0) : 0.0;
    final isOver = hasTarget && _consumed > _target;

    return AbsorbPointer(
      absorbing: _busy,
      child: Opacity(
        opacity: _busy ? 0.72 : 1,
        child: Material(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _open,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.borderSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // سرستون + دکمه فشرده ثبت وعده
                    Row(
                      textDirection: TextDirection.rtl,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'تغذیه امروز',
                                style: GymTypography.heading.copyWith(
                                  fontSize: 17,
                                  color: t.textPrimary,
                                ),
                                textDirection: TextDirection.rtl,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _loadingStats
                                    ? 'در حال بارگذاری...'
                                    : _statusLine,
                                style: GymTypography.meta.tabular.copyWith(
                                  fontSize: 12.5,
                                  color: isOver
                                      ? t.danger.fg
                                      : t.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textDirection: TextDirection.rtl,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: t.accentSoft,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: t.accentBorder),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            textDirection: TextDirection.rtl,
                            children: [
                              Icon(
                                LucideIcons.plus,
                                size: 15,
                                color: t.inkAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'ثبت وعده',
                                style: GymTypography.metaStrong.copyWith(
                                  fontSize: 12.5,
                                  color: t.inkAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // چیدمان نامتقارن RTL: حلقه طلایی کالری (راست) + ۳ ماکرو زنده (چپ)
                    Row(
                      textDirection: TextDirection.rtl,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _CalorieTelemetryRing(
                          progress: _loadingStats ? 0 : ratio,
                          consumedLabel: _loadingStats
                              ? '—'
                              : GymNumbers.integer(_consumed),
                          targetLabel: hasTarget
                              ? 'از ${GymNumbers.integer(_target)}'
                              : 'کالری',
                          ringColor: isOver ? t.danger.fg : t.accent,
                          trackColor: t.neutralFill,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            children: [
                              _MacroBarRow(
                                label: 'پروتئین',
                                value: _protein,
                                target: _proteinTarget,
                                color: t.protein,
                                loading: _loadingStats,
                              ),
                              const SizedBox(height: 11),
                              _MacroBarRow(
                                label: 'کربوهیدرات',
                                value: _carbs,
                                target: _carbsTarget,
                                color: t.carbs,
                                loading: _loadingStats,
                              ),
                              const SizedBox(height: 11),
                              _MacroBarRow(
                                label: 'چربی',
                                value: _fat,
                                target: _fatTarget,
                                color: t.fat,
                                loading: _loadingStats,
                              ),
                            ],
                          ),
                        ),
                      ],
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

class _CalorieTelemetryRing extends StatelessWidget {
  const _CalorieTelemetryRing({
    required this.progress,
    required this.consumedLabel,
    required this.targetLabel,
    required this.ringColor,
    required this.trackColor,
  });

  final double progress;
  final String consumedLabel;
  final String targetLabel;
  final Color ringColor;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(96, 96),
            painter: _CalorieArcPainter(
              progress: progress,
              color: ringColor,
              trackColor: trackColor,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    consumedLabel,
                    style: GymTypography.heading.tabular.copyWith(
                      fontSize: 20,
                      height: 1.1,
                      color: t.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    targetLabel,
                    style: GymTypography.consoleDense.tabular.copyWith(
                      fontSize: 11,
                      color: t.textTertiary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CalorieArcPainter extends CustomPainter {
  const _CalorieArcPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.5;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2, false, trackPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_CalorieArcPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

class _MacroBarRow extends StatelessWidget {
  const _MacroBarRow({
    required this.label,
    required this.value,
    required this.target,
    required this.color,
    required this.loading,
  });

  final String label;
  final int value;
  final int target;
  final Color color;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final safeTarget = target > 0 ? target : 1;
    final ratio = loading ? 0.0 : (value / safeTarget).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          textDirection: TextDirection.rtl,
          children: [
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
              loading
                  ? '—'
                  : '${GymNumbers.integer(value)} / ${GymNumbers.integer(target)} گ',
              style: GymTypography.consoleDense.tabular.copyWith(
                fontSize: 11.5,
                color: t.textSecondary,
              ),
              textDirection: TextDirection.rtl,
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: t.neutralFill,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

/// کارت تحریریه تمام‌کادر مربی هوشمند — پرتره استودیویی + HUD بازیابی طلایی در چپ و متن RTL شفاف در راست.
class DashboardAiBanner extends StatelessWidget {
  const DashboardAiBanner({super.key});

  static const _coachPhoto = 'images/gymaicoach.jpg';
  static const _goldInk = Color(0xFFF5C249);
  static const _heroWhite = Color(0xFFF5F4EF);
  static const _heroMuted = Color(0xFFC9C7BE);

  void _openAiCoach(BuildContext context) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const CoachHomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final borderColor = t.isDark
        ? const Color(0x4DF2B738)
        : const Color(0x59C79221);

    return Container(
      height: 132,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0B0E),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _openAiCoach(context),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // تصویر استودیویی مربی هوش مصنوعی — سوژه و HUD طلایی سمت چپ کاملاً دست‌نخورده می‌ماند
              Image.asset(
                _coachPhoto,
                fit: BoxFit.cover,
                alignment: Alignment.centerLeft,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFF0A0B0E)),
              ),

              // گرادینت جهت‌دار RTL: فضای منفی تیره در راست، شفافیت ۱۰۰٪ روی مربی و حلقه طلایی در چپ
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerRight,
                      end: Alignment.centerLeft,
                      colors: [
                        Color(0xFC0A0B0E),
                        Color(0xEB0A0B0E),
                        Color(0x520A0B0E),
                        Color(0x000A0B0E),
                      ],
                      stops: [0.0, 0.42, 0.64, 0.80],
                    ),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 15, 18, 15),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: 0.58,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Row(
                          textDirection: TextDirection.rtl,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.sparkles,
                              size: 13,
                              color: _goldInk,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'هوش مصنوعی جیم‌آی',
                              style: TextStyle(
                                fontFamily: GymTypography.fontFamily,
                                fontSize: 11.5,
                                fontWeight: GymWeights.bold,
                                height: 1.2,
                                color: _goldInk,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'مربی هوشمند شما',
                          style: GymTypography.heading.copyWith(
                            fontSize: 17,
                            height: 1.25,
                            color: _heroWhite,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'طراحی برنامه و تحلیل تمرین',
                          style: GymTypography.meta.copyWith(
                            fontSize: 12.5,
                            color: _heroMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          textDirection: TextDirection.rtl,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'گفتگو با مربی',
                              style: GymTypography.metaStrong.copyWith(
                                fontSize: 13,
                                color: _goldInk,
                              ),
                            ),
                            const SizedBox(width: 3),
                            const Icon(
                              LucideIcons.chevronLeft,
                              size: 15,
                              color: _goldInk,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
