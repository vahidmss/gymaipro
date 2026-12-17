import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/design_system/animations/shimmer.dart';
import 'package:gymaipro/design_system/theme/gym_theme.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/weekly_muscle_heatmap_service.dart';
import 'package:gymaipro/widgets/exercise_muscle_heatmap_widget.dart';
import 'package:gymaipro/workout_log/screens/workout_log_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// نقشهٔ آناتومی تمرین ۷ روز اخیر روی استیج تله‌متری کربن آهنی با نمایش حرارتی طلایی.
class WeeklyMuscleHeatmapSection extends StatefulWidget {
  const WeeklyMuscleHeatmapSection({
    this.refreshToken = 0,
    this.initialResult,
    super.key,
  });

  final int refreshToken;
  final WeeklyMuscleHeatmapResult? initialResult;

  @override
  State<WeeklyMuscleHeatmapSection> createState() =>
      _WeeklyMuscleHeatmapSectionState();
}

class _WeeklyMuscleHeatmapSectionState
    extends State<WeeklyMuscleHeatmapSection> {
  final WeeklyMuscleHeatmapService _service = WeeklyMuscleHeatmapService();

  WeeklyMuscleHeatmapResult? _result;
  bool _isLoading = true;
  int _loadRequestId = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialResult != null) {
      _result = widget.initialResult;
      _isLoading = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 160), () {
        if (mounted) unawaited(_load());
      });
    });
  }

  @override
  void didUpdateWidget(WeeklyMuscleHeatmapSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialResult != null) {
      _result = widget.initialResult;
      _isLoading = false;
      return;
    }
    if (oldWidget.refreshToken != widget.refreshToken) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final requestId = ++_loadRequestId;
    if (mounted && !_isLoading) {
      setState(() => _isLoading = true);
    }

    final userId = GymBackend.instance.client.auth.currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final result = await _service.loadForUser(userId);
      if (mounted && requestId == _loadRequestId) {
        setState(() {
          _result = result;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted && requestId == _loadRequestId) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onCardTap() {
    final result = _result;
    if (result == null) return;

    if (result.hasHeatmapData) {
      _openDetailSheet();
      return;
    }

    unawaited(HapticFeedback.lightImpact());
    unawaited(
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const WorkoutLogScreen())),
    );
  }

  void _openDetailSheet() {
    final result = _result;
    if (result == null || !result.hasHeatmapData) return;

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          final t = ctx.tokens;
          return DraggableScrollableSheet(
            initialChildSize: 0.78,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            builder: (_, scrollController) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  border: Border(top: BorderSide(color: t.border)),
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: t.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'نقشهٔ تمرین ۷ روز اخیر',
                      textAlign: TextAlign.center,
                      style: GymTypography.heading.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      result.activityLine.isEmpty
                          ? 'شدت نسبی نسبت به پرکارترین عضله هفته'
                          : '${result.activityLine} · شدت نسبی هفته',
                      textAlign: TextAlign.center,
                      style: GymTypography.meta.tabular.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    ..._sheetInsightLines(result, t),
                    const SizedBox(height: 12),
                    ExerciseMuscleHeatmapWidget(muscleTargets: result.targets),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _buildSkeleton(context);

    final result = _result;
    if (result == null) return const SizedBox.shrink();

    final t = context.tokens;
    const stageTokens = GymTokens.dark;
    final copy = _HeatmapCopy.forResult(result);
    final trendLine = result.weekTrendLine;
    final stageBorder = t.isDark
        ? const Color(0x3DF2B738)
        : const Color(0x33111317);

    return Material(
      color: t.heroSurface,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _onCardTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: stageBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            copy.title,
                            style: GymTypography.heading.copyWith(
                              fontSize: 17,
                              color: stageTokens.textPrimary,
                            ),
                          ),
                          if (copy.subtitle.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              copy.subtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: GymTypography.meta.tabular.copyWith(
                                fontSize: 12.5,
                                color: stageTokens.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: stageTokens.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: stageTokens.accentBorder),
                      ),
                      child: Icon(
                        result.hasHeatmapData
                            ? LucideIcons.chevronLeft
                            : LucideIcons.plus,
                        size: 16,
                        color: stageTokens.inkAccent,
                      ),
                    ),
                  ],
                ),
                if (trendLine != null && trendLine.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Icon(
                        trendLine.contains('فعال‌تر') ||
                                trendLine.contains('اولین')
                            ? LucideIcons.trendingUp
                            : LucideIcons.activity,
                        size: 15,
                        color: stageTokens.inkAccent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          trendLine,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.meta.copyWith(
                            color: stageTokens.inkAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                // نقشه عضلانی همیشه روی استیج تاریک کربن آهنی برای حداکثر کنتراست درخشش حرارتی
                Theme(
                  data: GymTheme.dark,
                  child: ExerciseMuscleHeatmapWidget(
                    muscleTargets: result.targets,
                    compact: true,
                    embedded: true,
                    mapHeight: 184,
                  ),
                ),
                if (!result.hasHeatmapData) ...[
                  const SizedBox(height: 10),
                  Text(
                    copy.emptyHeadline.isNotEmpty
                        ? copy.emptyHeadline
                        : 'هنوز تمرینی در این هفته ثبت نشده است',
                    style: GymTypography.bodyStrong.copyWith(
                      color: stageTokens.textPrimary,
                    ),
                  ),
                  if (copy.emptySub.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      copy.emptySub,
                      style: GymTypography.meta.copyWith(
                        color: stageTokens.textSecondary,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _sheetInsightLines(
    WeeklyMuscleHeatmapResult result,
    GymTokens t,
  ) {
    final lines = <String>[
      if (result.balanceLine != null) result.balanceLine!,
      if (result.weekTrendLine != null) result.weekTrendLine!,
      if (result.programGapLine != null) result.programGapLine!,
    ];
    if (lines.isEmpty) return const [];

    return [
      const SizedBox(height: 10),
      ...lines.map(
        (line) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            line,
            textAlign: TextAlign.center,
            style: GymTypography.meta.copyWith(color: t.textSecondary),
          ),
        ),
      ),
    ];
  }

  Widget _buildSkeleton(BuildContext context) {
    return const GymShimmerBlock(height: 180, radius: 18);
  }
}

class _HeatmapDisplayCopy {
  const _HeatmapDisplayCopy({
    required this.title,
    required this.subtitle,
    required this.emptyHeadline,
    required this.emptySub,
  });

  final String title;
  final String subtitle;
  final String emptyHeadline;
  final String emptySub;
}

abstract final class _HeatmapCopy {
  static _HeatmapDisplayCopy forResult(WeeklyMuscleHeatmapResult result) {
    if (result.hasHeatmapData) {
      final activity = result.activityLine;
      const relative = 'شدت نسبی عضلات هفته';
      return _HeatmapDisplayCopy(
        title: 'نقشهٔ تمرین هفته',
        subtitle: activity.isEmpty ? relative : '$activity · $relative',
        emptyHeadline: '',
        emptySub: '',
      );
    }

    if (result.hasAnyWorkout) {
      return _HeatmapDisplayCopy(
        title: 'نقشهٔ تمرین هفته',
        subtitle: result.activityLine,
        emptyHeadline: 'تمرین شما ثبت شده است',
        emptySub:
            'با ثبت حرکات دارای نقشه عضلانی، پوشش تمرینی هفته اینجا نمایش داده می‌شود.',
      );
    }

    return const _HeatmapDisplayCopy(
      title: 'نقشهٔ تمرین هفته',
      subtitle: '۷ روز اخیر',
      emptyHeadline: 'این هفته هنوز تمرینی ثبت نشده است',
      emptySub:
          'اولین جلسه تمرینی خود را ثبت کنید تا توزیع عضلانی هفته نمایش داده شود.',
    );
  }
}
