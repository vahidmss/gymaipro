import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_button.dart';
import 'package:gymaipro/design_system/components/gym_card.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/live_workout/presentation/live_workout_theme.dart';
import 'package:gymaipro/features/product_experience/domain/coach_observation.dart';
import 'package:gymaipro/features/product_experience/navigation/program_modify_navigation.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/features/session_analysis/application/session_analysis_narrative_service.dart';
import 'package:gymaipro/features/session_analysis/domain/session_analysis_snapshot.dart';
import 'package:gymaipro/workout_log/models/previous_exercise_performance.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// Embeddable analysis body for the completed workout day.
class SessionAnalysisBody extends StatefulWidget {
  const SessionAnalysisBody({
    required this.snapshot,
    this.onResumeEditing,
    this.onNarrativeReady,
    this.narrativeService,
    this.compact = false,
    super.key,
  });

  final SessionAnalysisSnapshot snapshot;
  final VoidCallback? onResumeEditing;
  final ValueChanged<String>? onNarrativeReady;
  final SessionAnalysisNarrativeService? narrativeService;
  final bool compact;

  @override
  State<SessionAnalysisBody> createState() => _SessionAnalysisBodyState();
}

class _SessionAnalysisBodyState extends State<SessionAnalysisBody> {
  late final SessionAnalysisNarrativeService _narrativeService;
  String? _narrative;
  bool _loadingNarrative = true;

  @override
  void initState() {
    super.initState();
    _narrativeService =
        widget.narrativeService ?? SessionAnalysisNarrativeService();
    final stored = widget.snapshot.coachNarrative?.trim();
    if (stored != null && stored.isNotEmpty) {
      _narrative = stored;
      _loadingNarrative = false;
    } else {
      _loadNarrative();
    }
  }

  @override
  void didUpdateWidget(covariant SessionAnalysisBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.coachNarrative != widget.snapshot.coachNarrative ||
        oldWidget.snapshot.debrief.headline !=
            widget.snapshot.debrief.headline ||
        oldWidget.snapshot.completedSets != widget.snapshot.completedSets) {
      final stored = widget.snapshot.coachNarrative?.trim();
      if (stored != null && stored.isNotEmpty) {
        _loadingNarrative = false;
        _narrative = stored;
      } else {
        _loadingNarrative = true;
        _narrative = null;
        _loadNarrative();
      }
    }
  }

  Future<void> _loadNarrative() async {
    final text = await _narrativeService.narrate(widget.snapshot);
    if (!mounted) return;
    setState(() {
      _narrative = text;
      _loadingNarrative = false;
    });
    final ready = text?.trim();
    if (ready != null && ready.isNotEmpty) {
      widget.onNarrativeReady?.call(ready);
    }
  }

  Future<void> _onModifyPressed() async {
    if (!widget.snapshot.canModifyProgram) {
      await _showModifyLockedSheet();
      return;
    }
    await ProgramModifyNavigation.open(
      context,
      sessionDay: widget.snapshot.sessionDay,
      initialRequest: widget.snapshot.debrief.nextFocus,
    );
  }

  Future<void> _showModifyLockedSheet() async {
    final t = context.tokens;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final st = ctx.tokens;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    ProductCopy.modifyProgramLockedTitle,
                    style: GymTypography.heading.copyWith(color: st.textPrimary),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    ProductCopy.modifyProgramLockedBody,
                    style: GymTypography.body.copyWith(color: st.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  GymButton(
                    label: 'ساخت برنامه هوشمند شخصی',
                    icon: LucideIcons.sparkles,
                    fullWidth: true,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      WorkoutProgramRequestNavigation.open(context);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: TextButton.styleFrom(
                      foregroundColor: st.textSecondary,
                      textStyle: GymTypography.control,
                    ),
                    child: const Text('فعلاً نه'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.onResumeEditing != null) ...<Widget>[
          GymButton(
            label: ProductCopy.resumeSessionEditing,
            fullWidth: true,
            variant: GymButtonVariant.secondary,
            icon: LucideIcons.pencil,
            onPressed: widget.onResumeEditing,
          ),
          GymSpacing.gapMd,
        ],
        SessionAnalysisHeroStats(snapshot: snapshot),
        SessionAnalysisLoggedWorkSection(snapshot: snapshot),
        GymSpacing.gapMd,
        SessionAnalysisCoachNarrativeCard(
          loading: _loadingNarrative,
          narrative: _narrative,
          fallbackHeadline: snapshot.debrief.headline,
          fallbackBullets: snapshot.debrief.bullets,
          nextFocus: snapshot.debrief.nextFocus,
          completedExercises: snapshot.completedExercises,
          plannedExercises: snapshot.plannedExercises,
        ),
        if (snapshot.comparisons.isNotEmpty) ...<Widget>[
          GymSpacing.gapMd,
          SessionAnalysisComparisonsSection(comparisons: snapshot.comparisons),
        ],
        if (snapshot.suggestions.isNotEmpty) ...<Widget>[
          GymSpacing.gapMd,
          SessionAnalysisSuggestionsSection(
            suggestions: snapshot.suggestions,
          ),
        ],
        if (snapshot.observations.isNotEmpty) ...<Widget>[
          GymSpacing.gapMd,
          SessionAnalysisObservationsSection(
            observations: snapshot.observations,
          ),
        ],
        GymSpacing.gapMd,
        GymCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(ProductCopy.modifyProgramTitle, style: context.lwTitle),
              GymSpacing.gapSm,
              Text(
                snapshot.canModifyProgram
                    ? ProductCopy.modifyProgramHint
                    : ProductCopy.modifyProgramLockedHint,
                style: context.lwCaption,
              ),
              GymSpacing.gapMd,
              GymButton(
                label: snapshot.canModifyProgram
                    ? ProductCopy.modifyProgramTitle
                    : ProductCopy.modifyProgramLockedCta,
                fullWidth: true,
                icon: snapshot.canModifyProgram
                    ? LucideIcons.pencil
                    : LucideIcons.lock,
                variant: snapshot.canModifyProgram
                    ? GymButtonVariant.primary
                    : GymButtonVariant.secondary,
                onPressed: _onModifyPressed,
              ),
            ],
          ),
        ),
        SizedBox(height: widget.compact ? 24 : 40),
      ],
    );
  }
}

class SessionAnalysisHeroStats extends StatelessWidget {
  const SessionAnalysisHeroStats({required this.snapshot, super.key});

  final SessionAnalysisSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final calories = snapshot.estimatedCaloriesKcal;
    final title = snapshot.sessionDay?.trim().isNotEmpty == true
        ? snapshot.sessionDay!.trim()
        : (snapshot.focus.isNotEmpty ? snapshot.focus : snapshot.programTitle);

    final stats = <String>[
      if (snapshot.durationMinutes >= 5) '${snapshot.durationMinutes} دقیقه',
      '${snapshot.completedSets}/${snapshot.totalSets} ست',
      '${snapshot.completedExercises}/${snapshot.plannedExercises} حرکت',
      if (snapshot.totalVolumeKg > 0)
        'حجم ${snapshot.totalVolumeKg.round()} کیلو',
      if (calories != null) ProductCopy.estimatedCaloriesLabel(calories),
    ];

    return GymCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: context.lwTitle),
          if (snapshot.programTitle.trim().isNotEmpty &&
              snapshot.programTitle != title) ...<Widget>[
            GymSpacing.gapXs,
            Text(snapshot.programTitle, style: context.lwCaption),
          ],
          GymSpacing.gapMd,
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: t.neutralFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Text(
              stats.join('  •  '),
              style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
            ),
          ),
          if (snapshot.isIncomplete) ...<Widget>[
            GymSpacing.gapMd,
            Text(
              ProductCopy.incompleteSessionHint(
                completed: snapshot.completedExercises,
                planned: snapshot.plannedExercises,
              ),
              style: GymTypography.metaStrong.copyWith(color: t.warning.fg),
            ),
          ],
        ],
      ),
    );
  }
}

class SessionAnalysisLoggedWorkSection extends StatelessWidget {
  const SessionAnalysisLoggedWorkSection({required this.snapshot, super.key});

  final SessionAnalysisSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final rows = snapshot.comparisons
        .where((item) => item.todaySets.isNotEmpty)
        .toList(growable: false);
    final skipped = snapshot.skippedExerciseNames
        .where((name) => name.trim().isNotEmpty)
        .toList(growable: false);
    if (rows.isEmpty && skipped.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: GymSpacing.md),
      child: GymCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(ProductCopy.sessionLoggedWorkTitle, style: context.lwTitle),
            GymSpacing.gapSm,
            for (var i = 0; i < rows.length; i++) ...<Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        rows[i].exerciseName,
                        style: GymTypography.metaStrong.copyWith(
                          color: t.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _joinSets(rows[i].todaySets),
                        textAlign: TextAlign.left,
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (i < rows.length - 1)
                Divider(height: 1, color: t.borderSubtle),
            ],
            if (skipped.isNotEmpty) ...<Widget>[
              GymSpacing.gapSm,
              Text(
                'انجام نشده: ${skipped.take(4).join('، ')}'
                '${skipped.length > 4 ? '...' : ''}',
                style: GymTypography.metaStrong.copyWith(color: t.warning.fg),
              ),
              GymSpacing.gapXs,
              Text(
                ProductCopy.skippedExercisesCoachNote,
                style: context.lwCaption,
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _joinSets(List<PreviousExerciseSet> sets) {
    if (sets.isEmpty) return '-';
    final body = sets.map((s) => s.summaryLabel).join(' / ');
    return '\u2066$body\u2069';
  }
}

class SessionAnalysisCoachNarrativeCard extends StatelessWidget {
  const SessionAnalysisCoachNarrativeCard({
    required this.loading,
    required this.fallbackHeadline,
    required this.fallbackBullets,
    required this.nextFocus,
    required this.completedExercises,
    required this.plannedExercises,
    this.narrative,
    super.key,
  });

  final bool loading;
  final String? narrative;
  final String fallbackHeadline;
  final List<String> fallbackBullets;
  final String nextFocus;
  final int completedExercises;
  final int plannedExercises;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final uniqueBullets = <String>[];
    for (final b in fallbackBullets) {
      final trimmed = b.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed == nextFocus.trim()) continue;
      if (!uniqueBullets.contains(trimmed)) uniqueBullets.add(trimmed);
    }

    return GymCard(
      variant: GymCardVariant.insight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(ProductCopy.sessionDebriefTitle, style: context.lwTitle),
          GymSpacing.gapXs,
          Text(
            '$completedExercises از $plannedExercises حرکت',
            style: context.lwCaption,
          ),
          GymSpacing.gapMd,
          if (loading)
            Text(ProductCopy.sessionAnalysisThinking, style: context.lwCaption)
          else if (narrative != null && narrative!.trim().isNotEmpty)
            Text(narrative!, style: context.lwBody)
          else ...<Widget>[
            Text(fallbackHeadline, style: context.lwBodyStrong),
            GymSpacing.gapSm,
            for (final bullet in uniqueBullets.take(5))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• $bullet', style: context.lwBody),
              ),
          ],
          if (nextFocus.trim().isNotEmpty) ...<Widget>[
            GymSpacing.gapMd,
            Text(
              ProductCopy.nextFocusTitle,
              style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
            ),
            GymSpacing.gapXs,
            Text(nextFocus, style: context.lwBody),
          ],
        ],
      ),
    );
  }
}

class SessionAnalysisComparisonsSection extends StatelessWidget {
  const SessionAnalysisComparisonsSection({
    required this.comparisons,
    super.key,
  });

  final List<SessionExerciseComparison> comparisons;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GymCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(ProductCopy.sessionCompareTitle, style: context.lwTitle),
          GymSpacing.gapMd,
          for (var i = 0; i < comparisons.length; i++) ...<Widget>[
            _ComparisonItemRow(item: comparisons[i]),
            if (i < comparisons.length - 1)
              Divider(height: 22, color: t.borderSubtle),
          ],
        ],
      ),
    );
  }
}

class _ComparisonItemRow extends StatelessWidget {
  const _ComparisonItemRow({required this.item});

  final SessionExerciseComparison item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(item.exerciseName, style: context.lwBodyStrong),
            ),
            if (item.badge != null) ...<Widget>[
              const SizedBox(width: 8),
              Text(
                item.badge!,
                style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
              ),
            ],
          ],
        ),
        GymSpacing.gapXs,
        Text('امروز: ${_joinSets(item.todaySets)}', style: context.lwCaption),
        if (item.hasPreviousHistory)
          Text(
            'قبل${_dateSuffix(item.previousLogDate)}: '
            '${_joinSets(item.previousSets)}',
            style: context.lwCaption,
          )
        else
          Text('اولین ثبت این حرکت', style: context.lwCaption),
        if (item.comparisonLine != null &&
            item.comparisonLine!.trim().isNotEmpty) ...<Widget>[
          GymSpacing.gapXs,
          Text(item.comparisonLine!, style: context.lwBody),
        ],
        if (item.decision?.targetLine != null) ...<Widget>[
          GymSpacing.gapXs,
          Text(item.decision!.targetLine!, style: context.lwBodyStrong),
        ],
      ],
    );
  }

  static String _joinSets(List<PreviousExerciseSet> sets) {
    if (sets.isEmpty) return '-';
    final body = sets.map((s) => s.summaryLabel).join(' / ');
    return '\u2066$body\u2069';
  }

  static String _dateSuffix(DateTime? date) {
    if (date == null) return '';
    final j = Jalali.fromDateTime(date);
    return ' (${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')})';
  }
}

class SessionAnalysisSuggestionsSection extends StatelessWidget {
  const SessionAnalysisSuggestionsSection({
    required this.suggestions,
    super.key,
  });

  final List<SessionNextSuggestion> suggestions;

  @override
  Widget build(BuildContext context) {
    return GymCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(ProductCopy.sessionSuggestionsTitle, style: context.lwTitle),
          GymSpacing.gapMd,
          for (final item in suggestions.take(8))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(item.title, style: context.lwBodyStrong),
                  const SizedBox(height: 2),
                  Text(item.body, style: context.lwBody),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class SessionAnalysisObservationsSection extends StatelessWidget {
  const SessionAnalysisObservationsSection({
    required this.observations,
    super.key,
  });

  final List<CoachObservation> observations;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GymCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(ProductCopy.coachObservationsTitle, style: context.lwTitle),
          GymSpacing.gapMd,
          for (final item in observations) ...<Widget>[
            Text(
              item.severityLabel,
              style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
            ),
            GymSpacing.gapXs,
            Text(item.message, style: context.lwBody),
            GymSpacing.gapMd,
          ],
        ],
      ),
    );
  }
}
