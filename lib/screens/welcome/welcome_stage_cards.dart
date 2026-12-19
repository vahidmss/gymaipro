import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shared sculpted Iron Obsidian surface container for onboarding UI previews.
///
/// Uses a single outer frame with subtle top-lit specular border and internal
/// `1px` hairlines instead of nested card-in-card cages.
class _ObsidianStageFrame extends StatelessWidget {
  const new({
    required this.child,
    required this.isCompact,
  });

  final Widget child;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(GymRadius.lg)),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF171A22),
              Color(0xFF111318),
              Color(0xFF0C0E12),
            ],
            stops: [0.0, 0.45, 1.0],
          ),
          border: Border.all(
            color: t.accentFill.withValues(alpha: 0.24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.36),
              blurRadius: 10,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(isCompact ? GymSpacing.lg : GymSpacing.xl),
          child: child,
        ),
      ),
    );
  }
}

/// Slide 1 live Persian UI preview: active workout session & set logging.
class WelcomeWorkoutStage extends StatelessWidget {
  const new({
    required this.isCompact,
    super.key,
  });

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final rowGap = isCompact ? GymSpacing.sm : GymSpacing.md;

    return _ObsidianStageFrame(
      isCompact: isCompact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.dumbbell,
                size: 18,
                color: t.inkAccent,
              ),
              const SizedBox(width: GymSpacing.sm),
              Expanded(
                child: Text(
                  'برنامه امروز · بالاتنه قدرتی',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.bodyStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Text(
                '۳ از ۴ ست',
                style: GymTypography.metaStrong.copyWith(
                  color: t.inkAccent,
                  fontFeatures: GymTypography.tabularFeatures,
                ),
              ),
            ],
          ),
          SizedBox(height: rowGap),
          Divider(height: 1, color: t.borderSubtle),
          SizedBox(height: rowGap),
          _ExercisePreviewRow(
            title: 'پرس سینه هالتر',
            prescription: '۴ × ۸ · ۸۵ کیلو',
            state: _ExerciseRowState.done,
            compact: isCompact,
          ),
          SizedBox(height: isCompact ? 6 : 8),
          _ExercisePreviewRow(
            title: 'زیربغل هالتر خم',
            prescription: '۴ × ۱۰ · ۷۰ کیلو',
            state: _ExerciseRowState.active,
            compact: isCompact,
          ),
          SizedBox(height: isCompact ? 6 : 8),
          _ExercisePreviewRow(
            title: 'نشر جانب دمبل',
            prescription: '۳ × ۱۲ · ۱۴ کیلو',
            state: _ExerciseRowState.upcoming,
            compact: isCompact,
          ),
          SizedBox(height: rowGap),
          Divider(height: 1, color: t.borderSubtle),
          SizedBox(height: rowGap),
          Row(
            children: [
              Expanded(
                child: Text(
                  'پیشرفت جلسه',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Text(
                '۷۵٪',
                style: GymTypography.metaStrong.copyWith(
                  color: t.textPrimary,
                  fontFeatures: GymTypography.tabularFeatures,
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.sm),
          ClipRRect(
            borderRadius: GymRadius.pill,
            child: SizedBox(
              height: 5,
              child: ColoredBox(
                color: t.borderSubtle,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: 0.75,
                    heightFactor: 1,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [t.accentFill, t.accentStrong],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ExerciseRowState { done, active, upcoming }

class _ExercisePreviewRow extends StatelessWidget {
  const new({
    required this.title,
    required this.prescription,
    required this.state,
    required this.compact,
  });

  final String title;
  final String prescription;
  final _ExerciseRowState state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final isActive = state == _ExerciseRowState.active;

    final IconData icon;
    final Color iconColor;
    switch (state) {
      case _ExerciseRowState.done:
        icon = LucideIcons.circleCheck;
        iconColor = t.success.fg;
      case _ExerciseRowState.active:
        icon = LucideIcons.flame;
        iconColor = t.inkAccent;
      case _ExerciseRowState.upcoming:
        icon = LucideIcons.circle;
        iconColor = t.textDisabled;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isActive ? t.accentSoft.withValues(alpha: 0.72) : Colors.transparent,
        borderRadius: const BorderRadius.all(Radius.circular(GymRadius.sm)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isActive ? GymSpacing.md : GymSpacing.xs,
          vertical: compact ? 7 : 9,
        ),
        child: Row(
          children: [
            Icon(icon, size: 17, color: iconColor),
            const SizedBox(width: GymSpacing.md),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (isActive ? GymTypography.bodyStrong : GymTypography.body)
                    .copyWith(
                      color: state == _ExerciseRowState.upcoming
                          ? t.textSecondary
                          : t.textPrimary,
                    ),
              ),
            ),
            const SizedBox(width: GymSpacing.sm),
            Flexible(
              child: Text(
                prescription,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.meta.copyWith(
                  color: isActive ? t.inkAccent : t.textTertiary,
                  fontFeatures: GymTypography.tabularFeatures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Slide 2 live Persian UI preview: daily macros & strength progression trend.
class WelcomeNutritionStage extends StatelessWidget {
  const new({
    required this.isCompact,
    super.key,
  });

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final gap = isCompact ? GymSpacing.sm : GymSpacing.md;

    return _ObsidianStageFrame(
      isCompact: isCompact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: isCompact ? 68 : 78,
                height: isCompact ? 68 : 78,
                child: const CustomPaint(
                  painter: _MacroRingPainter(),
                ),
              ),
              const SizedBox(width: GymSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '۲٬۴۵۰',
                      style: GymTypography.heroDisplay.copyWith(
                        fontSize: isCompact ? 24 : 28,
                        color: t.textPrimary,
                        fontFeatures: GymTypography.tabularFeatures,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'کیلوکالری هدف روزانه',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          Divider(height: 1, color: t.borderSubtle),
          SizedBox(height: gap),
          Row(
            children: [
              Expanded(
                child: _MacroColumn(
                  label: 'پروتئین',
                  value: '۱۶۵ گرم',
                  color: t.protein,
                  fill: 0.84,
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: _MacroColumn(
                  label: 'کربوهیدرات',
                  value: '۲۶۰ گرم',
                  color: t.carbs,
                  fill: 0.72,
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: _MacroColumn(
                  label: 'چربی مفید',
                  value: '۷۲ گرم',
                  color: t.fat,
                  fill: 0.64,
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          Divider(height: 1, color: t.borderSubtle),
          SizedBox(height: gap),
          Row(
            children: [
              Icon(LucideIcons.trendingUp, size: 16, color: t.success.fg),
              const SizedBox(width: GymSpacing.xs),
              Expanded(
                child: Text(
                  'روند قدرت ماهانه',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Text(
                '۱۲٪+',
                style: GymTypography.metaStrong.copyWith(
                  color: t.success.fg,
                  fontFeatures: GymTypography.tabularFeatures,
                ),
              ),
            ],
          ),
          const SizedBox(height: GymSpacing.sm),
          SizedBox(
            height: isCompact ? 42 : 52,
            child: const CustomPaint(
              painter: _StrengthTrendPainter(),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacroColumn extends StatelessWidget {
  const new({
    required this.label,
    required this.value,
    required this.color,
    required this.fill,
  });

  final String label;
  final String value;
  final Color color;
  final double fill;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.meta.copyWith(color: t.textTertiary),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.metaStrong.copyWith(
            color: t.textPrimary,
            fontFeatures: GymTypography.tabularFeatures,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: GymRadius.pill,
          child: SizedBox(
            height: 3.5,
            child: ColoredBox(
              color: t.borderSubtle,
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FractionallySizedBox(
                  widthFactor: fill,
                  heightFactor: 1,
                  child: ColoredBox(color: color),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MacroRingPainter extends CustomPainter {
  const new();

  @override
  void paint(Canvas canvas, Size size) {
    const t = GymTokens.dark;
    final center = size.center(Offset.zero);
    final radius = (size.shortestSide * 0.5) - 5;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = t.borderSubtle;
    canvas.drawCircle(center, radius, trackPaint);

    const gap = 0.14;
    final segments = <(double, Color)>[
      (math.pi * 0.78, t.protein),
      (math.pi * 0.62, t.carbs),
      (math.pi * 0.36, t.fat),
    ];

    var start = -math.pi / 2;
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;

    for (final (sweep, color) in segments) {
      arcPaint.color = color;
      canvas.drawArc(rect, start, sweep, false, arcPaint);
      start += sweep + gap;
    }

    // Center accent dot for visual anchor.
    canvas.drawCircle(
      center,
      3,
      Paint()..color = t.accentFill.withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(_MacroRingPainter oldDelegate) => false;
}

class _StrengthTrendPainter extends CustomPainter {
  const new();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    const t = GymTokens.dark;
    final points = <Offset>[
      Offset(0, size.height * 0.80),
      Offset(size.width * 0.18, size.height * 0.72),
      Offset(size.width * 0.36, size.height * 0.76),
      Offset(size.width * 0.56, size.height * 0.48),
      Offset(size.width * 0.76, size.height * 0.36),
      Offset(size.width, size.height * 0.14),
    ];

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midX = (p0.dx + p1.dx) * 0.5;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          t.accentFill.withValues(alpha: 0.24),
          t.accentFill.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [t.accentFill, t.accentStrong],
      ).createShader(Offset.zero & size);

    final tip = points.last;
    canvas
      ..drawPath(fillPath, fillPaint)
      ..drawPath(linePath, strokePaint)
      ..drawCircle(
        tip,
        5,
        Paint()..color = t.accentFill.withValues(alpha: 0.28),
      )
      ..drawCircle(tip, 2.8, Paint()..color = const Color(0xFFFFF2CC));
  }

  @override
  bool shouldRepaint(_StrengthTrendPainter oldDelegate) => false;
}

/// Slide 3 live Persian UI preview: verified human coaching + weekly check-in.
class WelcomeCoachStage extends StatelessWidget {
  const new({
    required this.isCompact,
    super.key,
  });

  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    const t = GymTokens.dark;
    final gap = isCompact ? GymSpacing.sm : GymSpacing.md;

    return _ObsidianStageFrame(
      isCompact: isCompact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: t.accentSoft,
                    border: Border.all(color: t.accentBorder),
                  ),
                  child: Center(
                    child: Text(
                      'آر',
                      style: GymTypography.bodyStrong.copyWith(
                        color: t.inkAccent,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: GymSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'آرش رادمهر',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GymTypography.bodyStrong.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          LucideIcons.badgeCheck,
                          size: 16,
                          color: t.inkAccent,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'مربی رسمی بدنسازی و فیتنس',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: gap),
          Divider(height: 1, color: t.borderSubtle),
          SizedBox(height: gap),
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.neutralFill.withValues(alpha: 0.72),
              borderRadius: const BorderRadius.all(
                Radius.circular(GymRadius.sm),
              ),
            ),
            child: Padding(
              padding: EdgeInsets.all(isCompact ? GymSpacing.md : GymSpacing.lg),
              child: Text(
                '«رکورد اسکوات این هفته عالی بود؛ از جلسه بعد ۵ کیلو به ست آخر اضافه کن و پروتئین شام را کامل ببند.»',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: GymTypography.meta.copyWith(
                  color: t.textPrimary,
                  height: 1.65,
                ),
              ),
            ),
          ),
          SizedBox(height: gap),
          Divider(height: 1, color: t.borderSubtle),
          SizedBox(height: gap),
          Row(
            children: [
              Icon(LucideIcons.calendar, size: 15, color: t.inkAccent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'چک‌این هفتگی',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.meta.copyWith(color: t.textSecondary),
                ),
              ),
              const SizedBox(width: GymSpacing.sm),
              Flexible(
                child: Text(
                  'پنج‌شنبه · ۱۸:۰۰',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                    fontFeatures: GymTypography.tabularFeatures,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
