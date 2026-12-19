import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/widgets/gymai_network_image.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class Client360OverviewTab extends StatelessWidget {
  const Client360OverviewTab({
    required this.overview,
    super.key,
    this.onAddNote,
  });

  final Client360Overview overview;
  final VoidCallback? onAddNote;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final pinnedNotes = overview.notes.where((n) => n.isPinned).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        if (pinnedNotes.isNotEmpty) ...[
          TrainerPanel(
            borderColor: p.tone(TrainerTone.warning).border,
            backgroundColor: Color.alphaBlend(
              p.tone(TrainerTone.warning).bg.withValues(alpha: 0.4),
              p.surface,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      LucideIcons.pin,
                      size: 15,
                      color: p.tone(TrainerTone.warning).fg,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'یادداشت‌های سنجاق‌شده مربی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final note in pinnedNotes.take(3)) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TrainerStatusPill(
                          label: TrainerConsoleFormat.noteCategoryLabel(
                            note.category,
                          ),
                          tone: TrainerConsoleFormat.noteCategoryTone(
                            note.category,
                          ),
                          compact: true,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            note.content,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              color: p.textPrimary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],

        // 14-day Adherence KPIs
        const TrainerSectionHeader(
          title: 'پایبندی ۱۴ روز اخیر',
          subtitle: 'گزارش واقعی تمرین و تغذیه ثبت‌شده توسط شاگرد',
          icon: LucideIcons.activity,
        ),
        const SizedBox(height: 10),
        TrainerResponsiveGrid(
          mobileColumns: 2,
          children: [
            TrainerMetricCard(
              label: 'پایبندی تمرین',
              value: '٪${TrainerConsoleFormat.count(overview.workoutPct14d)}',
              icon: LucideIcons.dumbbell,
              tone: overview.workoutPct14d >= 70
                  ? TrainerTone.success
                  : (overview.workoutPct14d >= 40
                      ? TrainerTone.warning
                      : TrainerTone.danger),
              caption:
                  '${TrainerConsoleFormat.count(overview.workoutDays14d)} روز ثبت تمرین در ۲ هفته',
              progress: overview.workoutPct14d / 100,
            ),
            TrainerMetricCard(
              label: 'پایبندی تغذیه',
              value: '٪${TrainerConsoleFormat.count(overview.foodPct14d)}',
              icon: LucideIcons.utensils,
              tone: overview.foodPct14d >= 70
                  ? TrainerTone.info
                  : TrainerTone.warning,
              caption:
                  '${TrainerConsoleFormat.count(overview.foodDays14d)} روز ثبت وعده غذایی',
              progress: overview.foodPct14d / 100,
            ),
          ],
        ),
        const SizedBox(height: 18),

        // Body Metrics & Weight Trend Chart
        const TrainerSectionHeader(
          title: 'روند وزن و شاخص‌های بدنی',
          subtitle: '۱۲ ثبت اخیر شاگرد',
          icon: LucideIcons.trendingUp,
        ),
        const SizedBox(height: 10),
        TrainerPanel(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  TrainerStatusPill(
                    label:
                        'وزن فعلی: ${overview.athlete.weight != null ? '${TrainerConsoleFormat.toPersianDigits(overview.athlete.weight!.toStringAsFixed(1))} ک‌گ' : 'ثبت نشده'}',
                    tone: TrainerTone.brand,
                  ),
                  if (overview.weightDelta != null)
                    TrainerStatusPill(
                      label:
                          'تغییر اخیر: ${overview.weightDelta! > 0 ? '+' : ''}${TrainerConsoleFormat.toPersianDigits(overview.weightDelta!.toStringAsFixed(1))} ک‌گ',
                      tone: overview.weightDelta! <= 0
                          ? TrainerTone.success
                          : TrainerTone.info,
                    ),
                  if (overview.athlete.height != null)
                    TrainerStatusPill(
                      label:
                          'قد: ${TrainerConsoleFormat.count(overview.athlete.height!.round())} سم',
                      tone: TrainerTone.neutral,
                    ),
                  TrainerStatusPill(
                    label:
                        'هدف: ${TrainerConsoleFormat.goalLabel(overview.athlete.fitnessGoal)}',
                    tone: TrainerTone.violet,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (overview.weightHistory.length < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'برای نمایش نمودار روند وزن، حداقل ۲ وزن‌کشی ثبت‌شده نیاز است.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      color: p.textSecondary,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 172,
                  child: _WeightTrendChart(points: overview.weightHistory),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeightTrendChart extends StatelessWidget {
  const _WeightTrendChart({required this.points});

  final List<ClientWeightPoint> points;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) return const SizedBox.shrink();
    final p = TrainerConsolePalette.of(context);
    final weights = points.map((e) => e.weight).toList();
    final minW = weights.reduce((a, b) => a < b ? a : b) - 1.5;
    final maxW = weights.reduce((a, b) => a > b ? a : b) + 1.5;
    final lastIdx = points.length - 1;
    final midIdx = points.length ~/ 2;

    return LineChart(
      LineChartData(
        minY: minW,
        maxY: maxW,
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => p.surfaceElevated,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final idx = spot.x.round().clamp(0, lastIdx);
                final pt = points[idx];
                final date = TrainerConsoleFormat.jalaliDate(pt.recordedAt);
                return LineTooltipItem(
                  '${TrainerConsoleFormat.toPersianDigits(pt.weight.toStringAsFixed(1))} ک‌گ\n$date',
                  TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                );
              }).toList();
            },
          ),
        ),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: p.borderSubtle, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              interval: 1,
              getTitlesWidget: (val, _) {
                final idx = val.round();
                if (idx < 0 || idx > lastIdx) return const SizedBox.shrink();
                final show = idx == 0 || idx == lastIdx || (lastIdx >= 3 && idx == midIdx);
                if (!show) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    TrainerConsoleFormat.jalaliDate(points[idx].recordedAt),
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 9.5,
                      color: p.textTertiary,
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 38,
              getTitlesWidget: (val, _) => Text(
                TrainerConsoleFormat.toPersianDigits(val.toStringAsFixed(0)),
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 10,
                  color: p.textTertiary,
                ),
              ),
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            isCurved: true,
            color: p.accent,
            barWidth: 2.6,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: p.accent.withValues(alpha: 0.14),
            ),
            spots: [
              for (var i = 0; i < points.length; i++)
                FlSpot(i.toDouble(), points[i].weight),
            ],
          ),
        ],
      ),
    );
  }
}

class Client360ProgramsTab extends StatelessWidget {
  const Client360ProgramsTab({
    required this.overview,
    required this.onCreateWorkout,
    required this.onCreateMeal,
    required this.onEditWorkout,
    required this.onEditMeal,
    required this.onAddCheckIn,
    required this.onReviewCheckIn,
    super.key,
    this.onAssignTemplate,
  });

  final Client360Overview overview;
  final VoidCallback onCreateWorkout;
  final VoidCallback onCreateMeal;
  final VoidCallback? onAssignTemplate;
  final ValueChanged<String> onEditWorkout;
  final ValueChanged<String> onEditMeal;
  final VoidCallback onAddCheckIn;
  final ValueChanged<TrainerCheckInModel> onReviewCheckIn;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        if (onAssignTemplate != null) ...[
          TrainerQuickActionTile(
            title: 'تخصیص یک‌کلیکی از بانک قالب‌ها',
            subtitle: 'ارسال فوری برنامه تمرینی یا غذایی از قالب‌های آماده شما',
            icon: LucideIcons.copyCheck,
            tone: TrainerTone.violet,
            onTap: onAssignTemplate!,
          ),
          const SizedBox(height: 16),
        ],
        TrainerSectionHeader(
          title: 'برنامه‌های تمرینی',
          icon: LucideIcons.dumbbell,
          trailing: TextButton.icon(
            onPressed: onCreateWorkout,
            icon: Icon(LucideIcons.plus, size: 15, color: p.accent),
            label: Text(
              'برنامه جدید',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (overview.workoutPrograms.isEmpty)
          TrainerEmptyPanel(
            icon: LucideIcons.dumbbell,
            title: 'برنامه تمرینی ارسال نشده است',
            subtitle: 'اولین برنامه تمرینی اختصاصی این شاگرد را طراحی کنید.',
            actionLabel: 'ساخت برنامه تمرینی',
            onAction: onCreateWorkout,
          )
        else
          for (final prog in overview.workoutPrograms) ...[
            TrainerPanel(
              onTap: () => onEditWorkout(prog.id),
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Icon(LucideIcons.dumbbell, size: 18, color: p.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          prog.title,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'ارسال: ${TrainerConsoleFormat.jalaliDate(prog.sentAt)} · اعتبار تا ${TrainerConsoleFormat.jalaliDate(prog.endDate)}',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TrainerStatusPill(
                    label: prog.isExpired
                        ? 'منقضی'
                        : (prog.isActive ? 'فعال' : 'آرشیو'),
                    tone: prog.isExpired
                        ? TrainerTone.neutral
                        : (prog.isActive
                            ? TrainerTone.success
                            : TrainerTone.warning),
                    compact: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 16),

        TrainerSectionHeader(
          title: 'برنامه‌های غذایی',
          icon: LucideIcons.utensils,
          trailing: TextButton.icon(
            onPressed: onCreateMeal,
            icon: Icon(
              LucideIcons.plus,
              size: 15,
              color: p.tone(TrainerTone.success).fg,
            ),
            label: Text(
              'رژیم جدید',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.tone(TrainerTone.success).fg,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (overview.mealPlans.isEmpty)
          TrainerEmptyPanel(
            icon: LucideIcons.utensils,
            title: 'برنامه غذایی ثبت نشده است',
            subtitle: 'برای این شاگرد برنامه غذایی اختصاصی بسازید.',
            actionLabel: 'ساخت برنامه غذایی',
            onAction: onCreateMeal,
          )
        else
          for (final meal in overview.mealPlans) ...[
            TrainerPanel(
              onTap: () => onEditMeal(meal.id),
              padding: const EdgeInsets.all(13),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.utensils,
                    size: 18,
                    color: p.tone(TrainerTone.success).fg,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meal.title,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'ارسال: ${TrainerConsoleFormat.jalaliDate(meal.sentAt)}${meal.targetCalories != null ? ' · ${TrainerConsoleFormat.count(meal.targetCalories!.round())} کالری' : ''}',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TrainerStatusPill(
                    label: meal.isActive ? 'فعال' : 'آرشیو',
                    tone: meal.isActive
                        ? TrainerTone.success
                        : TrainerTone.neutral,
                    compact: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 16),

        TrainerSectionHeader(
          title: 'چک‌این‌های شاگرد',
          icon: LucideIcons.clipboardCheck,
          trailing: TextButton.icon(
            onPressed: onAddCheckIn,
            icon: Icon(LucideIcons.plus, size: 15, color: p.accent),
            label: Text(
              'ثبت چک‌این',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: p.accent,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (overview.checkIns.isEmpty)
          TrainerEmptyPanel(
            icon: LucideIcons.clipboardCheck,
            title: 'هنوز چک‌اینی ثبت نشده است',
            subtitle:
                'وزن هفتگی، انرژی، خواب و یادداشت پایبندی شاگرد را اینجا پیگیری کنید.',
            actionLabel: 'ثبت اولین چک‌این',
            onAction: onAddCheckIn,
          )
        else
          for (final ci in overview.checkIns) ...[
            TrainerPanel(
              onTap: () => onReviewCheckIn(ci),
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        TrainerConsoleFormat.jalaliDate(ci.createdAt),
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      TrainerStatusPill(
                        label: ci.status == 'pending'
                            ? 'نیازمند بازخورد'
                            : 'بررسی‌شده',
                        tone: ci.status == 'pending'
                            ? TrainerTone.violet
                            : TrainerTone.success,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (ci.weightKg != null)
                        TrainerStatusPill(
                          label:
                              'وزن ${TrainerConsoleFormat.toPersianDigits(ci.weightKg!.toStringAsFixed(1))}',
                          tone: TrainerTone.brand,
                          compact: true,
                        ),
                      if (ci.adherenceScore != null)
                        TrainerStatusPill(
                          label:
                              'پایبندی ${TrainerConsoleFormat.count(ci.adherenceScore!)}٪',
                          tone: TrainerTone.success,
                          compact: true,
                        ),
                      if (ci.sleepQuality != null)
                        TrainerStatusPill(
                          label:
                              'خواب ${TrainerConsoleFormat.count(ci.sleepQuality!)}/۵',
                          tone: TrainerTone.info,
                          compact: true,
                        ),
                      if (ci.photos.isNotEmpty)
                        TrainerStatusPill(
                          label:
                              '${TrainerConsoleFormat.count(ci.photos.length)} تصویر',
                          icon: LucideIcons.image,
                          tone: TrainerTone.violet,
                          compact: true,
                        ),
                    ],
                  ),
                  if (ci.photos.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 54,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: ci.photos.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, idx) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            width: 54,
                            height: 54,
                            color: p.surfaceElevated,
                            child: GymaiNetworkImage(
                              imageUrl: ci.photos[idx],
                              width: 54,
                              height: 54,
                              fit: BoxFit.cover,
                              errorWidget: Icon(
                                LucideIcons.imageOff,
                                size: 16,
                                color: p.textTertiary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (ci.notes != null && ci.notes!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      ci.notes!,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                  if (ci.trainerFeedback != null &&
                      ci.trainerFeedback!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'بازخورد شما: ${ci.trainerFeedback!}',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.accent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}

class Client360NotesAndConfidentialTab extends StatelessWidget {
  const Client360NotesAndConfidentialTab({
    required this.overview,
    required this.onAddNote,
    required this.onTogglePin,
    required this.onDeleteNote,
    super.key,
    this.onEditNote,
  });

  final Client360Overview overview;
  final VoidCallback onAddNote;
  final ValueChanged<TrainerClientNoteModel>? onEditNote;
  final ValueChanged<TrainerClientNoteModel> onTogglePin;
  final ValueChanged<TrainerClientNoteModel> onDeleteNote;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final confidentialEntries = <MapEntry<String, String>>[];
    final visibleAlbumUrls = <String>[];
    final raw = overview.confidentialInfo;
    if (raw != null) {
      final photosVisible = raw['photos_visible_to_trainer'] != false;
      for (final e in raw.entries) {
        final key = e.key;
        final v = e.value;
        if (v == null) continue;
        if (key.endsWith('_id') ||
            key == 'id' ||
            key == 'updated_at' ||
            key == 'created_at' ||
            key == 'photos_visible_to_trainer') {
          continue;
        }
        if (key == 'photo_album') {
          if (photosVisible && v is List) {
            for (final item in v) {
              if (item is Map) {
                if (item['is_visible_to_trainer'] == false) continue;
                final url = (item['url'] ?? item['image_url'])?.toString().trim();
                if (url != null && url.isNotEmpty) visibleAlbumUrls.add(url);
              } else if (item is String && item.trim().isNotEmpty) {
                visibleAlbumUrls.add(item.trim());
              }
            }
          }
          continue;
        }
        if (v is Map) {
          for (final sub in v.entries) {
            final sv = sub.value;
            if (sv == null) continue;
            final sStr = sv is List
                ? sv.map((x) => x.toString()).where((x) => x.trim().isNotEmpty).join('، ')
                : sv.toString().trim();
            if (sStr.isEmpty || sStr == 'false' || sStr == 'null') continue;
            confidentialEntries.add(
              MapEntry(_labelForKey(sub.key.toString()), sStr),
            );
          }
          continue;
        }
        final str = v is List
            ? v.map((x) => x.toString()).where((x) => x.trim().isNotEmpty).join('، ')
            : v.toString().trim();
        if (str.isEmpty || str == 'false' || str == 'null') continue;
        confidentialEntries.add(MapEntry(_labelForKey(key), str));
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      children: [
        TrainerSectionHeader(
          title: 'یادداشت‌های خصوصی مربی (CRM)',
          subtitle: 'فقط برای شما قابل مشاهده است',
          icon: LucideIcons.stickyNote,
          trailing: FilledButton.icon(
            onPressed: onAddNote,
            style: FilledButton.styleFrom(
              backgroundColor: p.accent,
              foregroundColor: p.onAccent,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(LucideIcons.plus, size: 14),
            label: const Text(
              'یادداشت جدید',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (overview.notes.isEmpty)
          TrainerEmptyPanel(
            icon: LucideIcons.stickyNote,
            title: 'یادداشتی برای این شاگرد ثبت نشده',
            subtitle:
                'نکات مهم مانند محدودیت‌های مفصلی، سابقه مصدومیت، رکوردها یا ترجیحات غذایی را یادداشت کنید.',
            actionLabel: 'ثبت اولین یادداشت',
            onAction: onAddNote,
          )
        else
          for (final note in overview.notes) ...[
            TrainerPanel(
              borderColor: note.isPinned ? p.accentBorder : p.border,
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      TrainerStatusPill(
                        label: TrainerConsoleFormat.noteCategoryLabel(
                          note.category,
                        ),
                        tone: TrainerConsoleFormat.noteCategoryTone(
                          note.category,
                        ),
                        compact: true,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        TrainerConsoleFormat.relativeTime(note.updatedAt),
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 10.5,
                          color: p.textTertiary,
                        ),
                      ),
                      const Spacer(),
                      if (onEditNote != null)
                        IconButton(
                          tooltip: 'ویرایش یادداشت',
                          onPressed: () => onEditNote!(note),
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            LucideIcons.pencil,
                            size: 15,
                            color: p.textSecondary,
                          ),
                        ),
                      IconButton(
                        tooltip: note.isPinned ? 'برداشتن سنجاق' : 'سنجاق کردن',
                        onPressed: () => onTogglePin(note),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          note.isPinned ? LucideIcons.pinOff : LucideIcons.pin,
                          size: 16,
                          color: note.isPinned ? p.accent : p.textTertiary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'حذف یادداشت',
                        onPressed: () => onDeleteNote(note),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          LucideIcons.trash2,
                          size: 16,
                          color: p.tone(TrainerTone.danger).fg,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    note.content,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      color: p.textPrimary,
                      height: 1.55,
                    ),
                  ),
                  if (note.tags.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: note.tags
                          .map(
                            (t) => TrainerStatusPill(
                              label: '#$t',
                              tone: TrainerTone.neutral,
                              compact: true,
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 18),

        const TrainerSectionHeader(
          title: 'پرونده محرمانه و پزشکی شاگرد',
          subtitle: 'اطلاعات تکمیل‌شده توسط شاگرد (آسیب‌ها، داروها، شرایط جسمی)',
          icon: LucideIcons.shieldCheck,
        ),
        const SizedBox(height: 10),
        if (confidentialEntries.isEmpty)
          const TrainerEmptyPanel(
            icon: LucideIcons.fileLock2,
            title: 'پرونده محرمانه‌ای ثبت نشده است',
            subtitle:
                'شاگرد هنوز فرم اطلاعات محرمانه و پزشکی خود را در بخش باشگاه من تکمیل نکرده است.',
          )
        else
          TrainerPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < confidentialEntries.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: p.borderSubtle),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 115,
                          child: Text(
                            confidentialEntries[i].key,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            confidentialEntries[i].value,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.5,
                              color: p.textPrimary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (visibleAlbumUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'آلبوم تصاویر بدن (مجاز برای مربی)',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: visibleAlbumUrls.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) => ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: GymaiNetworkImage(
                          imageUrl: visibleAlbumUrls[idx],
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          errorWidget: Icon(
                            LucideIcons.imageOff,
                            size: 18,
                            color: p.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  String _labelForKey(String key) {
    return switch (key) {
      'injuries' => 'سابقه مصدومیت',
      'medical_conditions' => 'بیماری‌های زمینه‌ای',
      'medications' => 'داروهای مصرفی',
      'allergies' => 'حساسیت غذایی',
      'supplements' => 'مکمل‌های فعلی',
      'sleep_hours' => 'ساعت خواب',
      'training_days_per_week' => 'روزهای تمرین',
      'notes' => 'توضیحات شاگرد',
      'diet_preference' => 'رژیم / ترجیح غذایی',
      'smoking' => 'مصرف دخانیات',
      'alcohol' => 'مصرف الکل',
      'stress_level' => 'سطح استرس',
      'work_activity' => 'فعالیت شغلی',
      'equipment' => 'تجهیزات در دسترس',
      'has_body_photos' => 'وضعیت عکس بدن',
      _ => key.replaceAll('_', ' '),
    };
  }
}

class Client360SubscriptionsTab extends StatelessWidget {
  const Client360SubscriptionsTab({
    required this.overview,
    super.key,
    this.onOpenChat,
  });

  final Client360Overview overview;
  final VoidCallback? onOpenChat;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    if (overview.subscriptions.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(14),
        child: TrainerEmptyPanel(
          icon: LucideIcons.receipt,
          title: 'سابقه خرید یا اشتراکی ثبت نشده است',
          subtitle:
              'این شاگرد ممکن است به صورت دستی اضافه شده باشد یا هنوز پکیجی تهیه نکرده باشد.',
        ),
      );
    }

    final now = DateTime.now();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
      itemCount: overview.subscriptions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final sub = overview.subscriptions[index];
        final isConsulting = sub.serviceType == 'consulting';
        final daysLeft = sub.expiryDate?.difference(now).inDays;
        final isExpired = daysLeft != null && daysLeft < 0;
        final isExpiringSoon = daysLeft != null && daysLeft >= 0 && daysLeft <= 7;

        final (String statusLabel, TrainerTone statusTone) = isConsulting
            ? (isExpired ? 'مشاوره پایان‌یافته' : 'مشاوره فعال',
                isExpired ? TrainerTone.neutral : TrainerTone.info)
            : (sub.programStatus == 'completed'
                ? ('برنامه تحویل شد', TrainerTone.success)
                : ('در انتظار برنامه', TrainerTone.warning));

        return TrainerPanel(
          borderColor: (isExpired || isExpiringSoon)
              ? p.tone(TrainerTone.warning).border
              : p.border,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      TrainerConsoleFormat.serviceLabel(sub.serviceType),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  TrainerStatusPill(
                    label: statusLabel,
                    tone: statusTone,
                    compact: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  TrainerStatusPill(
                    label:
                        'سهم شما: ${TrainerConsoleFormat.tomanFromRial(sub.trainerAmountRial)}',
                    tone: TrainerTone.brand,
                    compact: true,
                  ),
                  TrainerStatusPill(
                    label:
                        'شروع: ${TrainerConsoleFormat.jalaliDate(sub.createdAt)}',
                    tone: TrainerTone.neutral,
                    compact: true,
                  ),
                  TrainerStatusPill(
                    label: isExpired
                        ? 'منقضی‌شده (${TrainerConsoleFormat.jalaliDate(sub.expiryDate)})'
                        : (daysLeft == 0
                            ? 'امروز منقضی می‌شود'
                            : (daysLeft != null
                                ? '${TrainerConsoleFormat.count(daysLeft)} روز مانده · ${TrainerConsoleFormat.jalaliDate(sub.expiryDate)}'
                                : 'انقضا: ${TrainerConsoleFormat.jalaliDate(sub.expiryDate)}')),
                    tone: isExpired
                        ? TrainerTone.danger
                        : (isExpiringSoon
                            ? TrainerTone.warning
                            : TrainerTone.info),
                    compact: true,
                  ),
                ],
              ),
              if (onOpenChat != null && (isExpired || isExpiringSoon)) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onOpenChat,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.accent,
                    side: BorderSide(color: p.accentBorder),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(LucideIcons.messageCircle, size: 15),
                  label: const Text(
                    'یادآوری تمدید در چت',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
