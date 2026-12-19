import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/components/gym_progress_ring.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/meal_log/services/water_log_service.dart';
import 'package:gymaipro/my_club/models/athlete_hub_models.dart';
import 'package:gymaipro/my_club/services/athlete_hub_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// تب «امروز» — مرکز فرماندهی روزانه ورزشکار (الهام‌گرفته از Niventa Quiet Chrome + Hevy + MacroFactor).
class MyClubTodayTab extends StatefulWidget {
  const MyClubTodayTab({
    required this.onJumpTab,
    super.key,
    this.initialSummary,
  });

  final ValueChanged<int> onJumpTab;
  final AthleteTodaySummary? initialSummary;

  @override
  State<MyClubTodayTab> createState() => _MyClubTodayTabState();
}

class _MyClubTodayTabState extends State<MyClubTodayTab> {
  final WaterLogService _waterService = WaterLogService();
  AthleteTodaySummary? _summary;
  bool _loading = true;
  String? _error;
  bool _savingWater = false;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSummary != null) {
      _summary = widget.initialSummary;
      _loading = false;
    } else {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = _summary == null;
        _error = null;
      });
    }
    try {
      final summary = await AthleteHubService.instance.getTodaySummary();
      final localWater = await _waterService.getMl(
        date: DateTime.now(),
        syncRemote: false,
      );
      final bestWater = summary.waterToday.amountMl >= localWater
          ? summary.waterToday.amountMl
          : localWater;
      if (bestWater != summary.waterToday.amountMl) {
        unawaited(
          _waterService.setMl(
            date: DateTime.now(),
            ml: bestWater,
            targetMl: summary.waterToday.targetMl,
          ),
        );
      } else {
        unawaited(
          _waterService.cacheLocalMl(date: DateTime.now(), ml: bestWater),
        );
      }
      if (!mounted) return;
      setState(() {
        _summary = summary.copyWith(
          waterToday: summary.waterToday.copyWith(amountMl: bestWater),
        );
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = GymErrorCopy.from(
          e,
          fallback: 'دریافت خلاصه امروز ممکن نشد؛ دوباره تلاش کنید.',
        );
        _loading = false;
      });
    }
  }

  Future<void> _adjustWater(int deltaMl) async {
    final current = _summary;
    if (current == null || _savingWater) return;
    HapticFeedback.selectionClick();
    final nextMl = (current.waterToday.amountMl + deltaMl).clamp(0, 15000);
    setState(() {
      _savingWater = true;
      _summary = current.copyWith(
        waterToday: current.waterToday.copyWith(amountMl: nextMl),
      );
    });
    try {
      await _waterService.setMl(
        date: DateTime.now(),
        ml: nextMl,
        targetMl: current.waterToday.targetMl,
      );
    } finally {
      if (mounted) setState(() => _savingWater = false);
    }
  }

  Future<void> _openWorkout({bool freeMode = false}) async {
    if (_isNavigating) return;
    _isNavigating = true;
    try {
      await Navigator.pushNamed(
        context,
        '/workout-log',
        arguments: freeMode ? const <String, dynamic>{'freeMode': true} : null,
      );
      if (mounted) unawaited(_load());
    } finally {
      _isNavigating = false;
    }
  }

  Future<void> _openMealLog() async {
    if (_isNavigating) return;
    _isNavigating = true;
    try {
      final planId = _summary?.activeMealPlan?.id;
      await Navigator.pushNamed(
        context,
        '/meal-log',
        arguments: planId != null && planId.isNotEmpty
            ? <String, dynamic>{'mealPlanId': planId}
            : null,
      );
      if (mounted) unawaited(_load());
    } finally {
      _isNavigating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_loading && _summary == null) {
      return Center(child: CircularProgressIndicator(color: t.accent));
    }

    if (_summary == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: GymRadius.radiusMd,
              border: Border.all(color: t.borderSubtle),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.wifiOff, size: 28, color: t.textSecondary),
                SizedBox(height: 12.h),
                Text(
                  _error ?? 'اطلاعات امروز در دسترس نیست',
                  textAlign: TextAlign.center,
                  style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
                ),
                SizedBox(height: 14.h),
                FilledButton.icon(
                  onPressed: _load,
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accent,
                    foregroundColor: t.onAccent,
                    elevation: 0,
                    minimumSize: const Size(0, 44),
                    shape: const RoundedRectangleBorder(
                      borderRadius: GymRadius.radiusSm,
                    ),
                  ),
                  icon: const Icon(LucideIcons.refreshCw, size: 16),
                  label: Text(
                    'تلاش مجدد',
                    style: GymTypography.control.copyWith(color: t.onAccent),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final summary = _summary!;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: RefreshIndicator(
        onRefresh: _load,
        color: t.accent,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 28.h),
          children: [
            _buildTodayWorkoutCard(t, summary),
            SizedBox(height: 12.h),
            _buildTodayNutritionCard(t, summary),
            SizedBox(height: 12.h),
            _buildWaterHydrationCard(t, summary),
            if (summary.recentPrs.isNotEmpty) ...[
              SizedBox(height: 12.h),
              _buildRecentPrsCard(t, summary),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTodayWorkoutCard(GymTokens t, AthleteTodaySummary summary) {
    final active = summary.activeWorkoutProgram;
    final wt = summary.workoutToday;
    final hasProgram = active != null && !active.isExpired;

    final subtitle = wt.hasLogged
        ? '${GymNumbers.integer(wt.exercisesCount)} حرکت · ${GymNumbers.integer(wt.setsCount)} ست · ${GymNumbers.kg(wt.volumeKg, fractionDigits: 0)} حجم'
        : hasProgram
        ? '${GymNumbers.integer(active.sessionsCount)} جلسه در برنامه فعال · آماده شروع'
        : 'برنامه فعالی ندارید؛ می‌توانید تمرین آزاد ثبت کنید';

    const goldAccent = Color(0xFFF2B738);
    const goldInk = Color(0xFFF5C249);
    const obsidianInk = Color(0xFF0A0906);
    const heroWhite = Color(0xFFF5F4EF);
    const heroMuted = Color(0xFFD2D0C8);

    return Container(
      decoration: BoxDecoration(
        color: t.heroSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: t.isDark ? const Color(0x4DF2B738) : const Color(0x59C79221),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.34 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'images/log.png',
              fit: BoxFit.cover,
              alignment: const Alignment(-0.35, -0.15),
              errorBuilder: (_, _, _) => ColoredBox(color: t.heroSurface),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [
                      Color(0xF508090B),
                      Color(0xD908090B),
                      Color(0x6608090B),
                      Color(0x2608090B),
                    ],
                    stops: [0.0, 0.42, 0.74, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0x26F2B738),
                        borderRadius: GymRadius.radiusSm,
                        border: Border.all(color: const Color(0x59F2B738)),
                      ),
                      child: const Icon(
                        LucideIcons.dumbbell,
                        color: goldInk,
                        size: 18,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hasProgram ? active.title : 'تمرین امروز',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.heading.copyWith(
                              fontSize: 17,
                              color: heroWhite,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            subtitle,
                            style: GymTypography.meta
                                .copyWith(color: heroMuted)
                                .tabular,
                          ),
                        ],
                      ),
                    ),
                    if (hasProgram)
                      TextButton(
                        onPressed: () => widget.onJumpTab(MyClubTabs.programs),
                        style: TextButton.styleFrom(
                          foregroundColor: goldInk,
                          minimumSize: const Size(44, 40),
                          padding: EdgeInsets.symmetric(horizontal: 8.w),
                        ),
                        child: Text(
                          'برنامه‌ها',
                          style: GymTypography.metaStrong.copyWith(
                            color: goldInk,
                          ),
                        ),
                      ),
                  ],
                ),
                if (summary.streakDays > 0 ||
                    summary.weeklyWorkoutDays > 0 ||
                    wt.hasLogged) ...[
                  SizedBox(height: 10.h),
                  Wrap(
                    spacing: 14.w,
                    runSpacing: 4.h,
                    children: [
                      if (wt.hasLogged)
                        Text(
                          'تمرین امروز ثبت شد',
                          style: GymTypography.metaStrong.copyWith(
                            color: const Color(0xFF34D399),
                          ),
                        ),
                      if (summary.streakDays > 0)
                        Text(
                          '${GymNumbers.integer(summary.streakDays)} روز متوالی',
                          style: GymTypography.meta
                              .copyWith(color: goldInk)
                              .tabular,
                        ),
                      if (summary.weeklyWorkoutDays > 0)
                        Text(
                          'هفتگی ${GymNumbers.ratio(summary.weeklyWorkoutDays, 7, separator: '/')}',
                          style: GymTypography.meta
                              .copyWith(color: heroMuted)
                              .tabular,
                        ),
                    ],
                  ),
                ],
                SizedBox(height: 16.h),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: FilledButton.icon(
                        onPressed: () => _openWorkout(freeMode: !hasProgram),
                        style: FilledButton.styleFrom(
                          backgroundColor: goldAccent,
                          foregroundColor: obsidianInk,
                          elevation: 0,
                          minimumSize: const Size(0, 46),
                          padding: EdgeInsets.symmetric(vertical: 11.h),
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        icon: Icon(
                          wt.hasLogged ? LucideIcons.play : LucideIcons.zap,
                          size: 16,
                        ),
                        label: Text(
                          wt.hasLogged
                              ? 'ادامه تمرین امروز'
                              : hasProgram
                              ? 'شروع تمرین امروز'
                              : 'شروع تمرین آزاد',
                          style: GymTypography.metaStrong.copyWith(
                            color: obsidianInk,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: hasProgram
                            ? () => _openWorkout(freeMode: true)
                            : () => widget.onJumpTab(MyClubTabs.programs),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xA612151C),
                          foregroundColor: heroWhite,
                          side: const BorderSide(color: Color(0x40FFFFFF)),
                          minimumSize: const Size(0, 46),
                          padding: EdgeInsets.symmetric(vertical: 11.h),
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        icon: Icon(
                          hasProgram
                              ? LucideIcons.plus
                              : LucideIcons.folderKanban,
                          size: 16,
                        ),
                        label: Text(
                          hasProgram ? 'تمرین آزاد' : 'برنامه‌ها',
                          style: GymTypography.metaStrong.copyWith(
                            color: heroWhite,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayNutritionCard(GymTokens t, AthleteTodaySummary summary) {
    final nt = summary.nutritionToday;
    final calRatio = nt.targetCalories > 0
        ? (nt.calories / nt.targetCalories).clamp(0.0, 1.0)
        : 0.0;
    final remaining = (nt.targetCalories - nt.calories).clamp(0, 99999);

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GymProgressRing(
                value: calRatio,
                size: 62,
                strokeWidth: 6.5,
                color: t.accent,
                trackColor: t.neutralFill,
                label: GymNumbers.percent(calRatio * 100),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.activeMealPlan?.title ?? 'تغذیه روزانه',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.heading.copyWith(
                        fontSize: 16,
                        color: t.textPrimary,
                      ),
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      '${GymNumbers.integer(nt.calories)} از ${GymNumbers.kcal(nt.targetCalories)} · ${GymNumbers.integer(remaining)} باقی‌مانده',
                      style: GymTypography.meta
                          .copyWith(color: t.textSecondary)
                          .tabular,
                    ),
                  ],
                ),
              ),
              if (nt.supplementsTotal > 0)
                Text(
                  'مکمل ${GymNumbers.ratio(nt.supplementsCompleted, nt.supplementsTotal, separator: '/')}',
                  style: GymTypography.metaStrong
                      .copyWith(
                        color: nt.supplementsCompleted >= nt.supplementsTotal
                            ? t.success.fg
                            : t.info.fg,
                      )
                      .tabular,
                ),
            ],
          ),
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: _MacroBarTile(
                  label: 'پروتئین',
                  current: nt.protein,
                  target: nt.targetProtein.toDouble(),
                  color: t.protein,
                  tokens: t,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _MacroBarTile(
                  label: 'کربوهیدرات',
                  current: nt.carbs,
                  target: nt.targetCarbs.toDouble(),
                  color: t.carbs,
                  tokens: t,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: _MacroBarTile(
                  label: 'چربی',
                  current: nt.fat,
                  target: nt.targetFat.toDouble(),
                  color: t.fat,
                  tokens: t,
                ),
              ),
            ],
          ),
          SizedBox(height: 14.h),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _openMealLog,
              style: OutlinedButton.styleFrom(
                foregroundColor: t.inkAccent,
                side: BorderSide(color: t.accentBorder),
                minimumSize: const Size(0, 44),
                padding: EdgeInsets.symmetric(vertical: 10.h),
                shape: const RoundedRectangleBorder(
                  borderRadius: GymRadius.radiusSm,
                ),
              ),
              icon: const Icon(LucideIcons.circlePlus, size: 16),
              label: Text(
                nt.loggedItemsCount > 0
                    ? 'ادامه ثبت تغذیه (${GymNumbers.integer(nt.loggedItemsCount)} مورد)'
                    : 'ثبت وعده غذایی امروز',
                style: GymTypography.metaStrong
                    .copyWith(color: t.inkAccent)
                    .tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaterHydrationCard(GymTokens t, AthleteTodaySummary summary) {
    final w = summary.waterToday;
    final ratio = w.targetMl > 0
        ? (w.amountMl / w.targetMl).clamp(0.0, 1.0)
        : 0.0;
    final glasses = (w.amountMl / 250).floor();
    final targetGlasses = (w.targetMl / 250).ceil();

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: t.info.bg,
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.info.border),
            ),
            child: Icon(LucideIcons.droplets, color: t.info.fg, size: 18),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'آب روزانه · ${GymNumbers.integer(w.amountMl)} از ${GymNumbers.ml(w.targetMl)}',
                  style: GymTypography.metaStrong
                      .copyWith(color: t.textPrimary)
                      .tabular,
                ),
                SizedBox(height: 6.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 5,
                    backgroundColor: t.neutralFill,
                    valueColor: AlwaysStoppedAnimation<Color>(t.info.fg),
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '${GymNumbers.integer(glasses)} از ${GymNumbers.integer(targetGlasses)} لیوان',
                  style: GymTypography.meta
                      .copyWith(color: t.textSecondary)
                      .tabular,
                ),
              ],
            ),
          ),
          SizedBox(width: 6.w),
          IconButton(
            tooltip: 'کم کردن ۱ لیوان',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: w.amountMl >= 250 && !_savingWater
                ? () => _adjustWater(-250)
                : null,
            icon: const Icon(LucideIcons.circleMinus, size: 22),
            color: t.textSecondary,
          ),
          IconButton(
            tooltip: 'افزودن ۱ لیوان (۲۵۰ میلی‌لیتر)',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            onPressed: !_savingWater ? () => _adjustWater(250) : null,
            icon: const Icon(LucideIcons.circlePlus, size: 24),
            color: t.info.fg,
          ),
        ],
      ),
    );
  }

  Widget _buildRecentPrsCard(GymTokens t, AthleteTodaySummary summary) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusMd,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.trophy, color: t.inkAccent, size: 18),
              SizedBox(width: 8.w),
              Text(
                'رکوردهای شخصی برتر',
                style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          for (var i = 0; i < summary.recentPrs.take(4).length; i++) ...[
            if (i > 0) Divider(height: 16, thickness: 1, color: t.borderSubtle),
            Row(
              children: [
                Expanded(
                  child: Text(
                    summary.recentPrs[i].exerciseName ??
                        'حرکت ${GymNumbers.integer(summary.recentPrs[i].exerciseId)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GymTypography.metaStrong.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  '${GymNumbers.kg(summary.recentPrs[i].best1RmKg, fractionDigits: 0)} · ${GymNumbers.integer(summary.recentPrs[i].maxWeightKg.round())}×${GymNumbers.integer(summary.recentPrs[i].maxReps)}',
                  style: GymTypography.metaStrong
                      .copyWith(color: t.inkAccent)
                      .tabular,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroBarTile extends StatelessWidget {
  const _MacroBarTile({
    required this.label,
    required this.current,
    required this.target,
    required this.color,
    required this.tokens,
  });

  final String label;
  final double current;
  final double target;
  final Color color;
  final GymTokens tokens;

  @override
  Widget build(BuildContext context) {
    final ratio = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.meta.copyWith(color: tokens.textSecondary),
        ),
        SizedBox(height: 2.h),
        Text(
          GymNumbers.grams(current.round()),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.metaStrong
              .copyWith(color: tokens.textPrimary)
              .tabular,
        ),
        SizedBox(height: 5.h),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 5,
            backgroundColor: tokens.neutralFill,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
