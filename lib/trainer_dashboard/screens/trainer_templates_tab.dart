import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Reusable Workout & Meal Program Templates Studio with 1-click client assignment.
class TrainerTemplatesTab extends StatefulWidget {
  const TrainerTemplatesTab({super.key});

  @override
  State<TrainerTemplatesTab> createState() => _TrainerTemplatesTabState();
}

class _TrainerTemplatesTabState extends State<TrainerTemplatesTab> {
  bool _loading = true;
  String? _error;
  String _kindFilter = 'all';
  List<TrainerProgramTemplateModel> _templates = <TrainerProgramTemplateModel>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final list = await TrainerConsoleService.instance.getTemplates(
        kind: _kindFilter == 'all' ? null : _kindFilter,
      );
      SafeSetState.call(this, () {
        _templates = list;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری قالب‌های برنامه';
        _loading = false;
      });
    }
  }

  Future<void> _showCreateTemplateSheet() async {
    final p = TrainerConsolePalette.of(context);
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final goalCtrl = TextEditingController(text: 'عضله‌سازی');
    final levelCtrl = TextEditingController(text: 'متوسط');
    final notesCtrl = TextEditingController();
    var kind = 'workout';
    var weeks = 4;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ساخت قالب برنامه جدید',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'workout',
                      label: Text('قالب تمرینی'),
                      icon: Icon(LucideIcons.dumbbell, size: 15),
                    ),
                    ButtonSegment(
                      value: 'meal',
                      label: Text('قالب غذایی'),
                      icon: Icon(LucideIcons.utensils, size: 15),
                    ),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) =>
                      setModalState(() => kind = s.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: titleCtrl,
                  decoration: InputDecoration(
                    labelText: 'عنوان قالب',
                    hintText: 'مثلاً: هایپرتروفی ۴ روزه بالاتنه / پایین‌تنه',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: goalCtrl,
                        decoration: InputDecoration(
                          labelText: 'هدف',
                          filled: true,
                          fillColor: p.surfaceElevated,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: levelCtrl,
                        decoration: InputDecoration(
                          labelText: 'سطح',
                          filled: true,
                          fillColor: p.surfaceElevated,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'مدت قالب: ${TrainerConsoleFormat.count(weeks)} هفته',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.textSecondary,
                      ),
                    ),
                    Expanded(
                      child: Slider(
                        value: weeks.toDouble(),
                        min: 1,
                        max: 16,
                        divisions: 15,
                        activeColor: p.accent,
                        onChanged: (v) =>
                            setModalState(() => weeks = v.round()),
                      ),
                    ),
                  ],
                ),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'توضیح کوتاه قالب',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: 'ساختار و دستورالعمل اجرایی (جلسات / وعده‌ها)',
                    hintText: 'روز ۱: سینه و پشت‌بازو · روز ۲: پشت و جلوبازو ...',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.pop(ctx, true);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(LucideIcons.save, size: 16),
                  label: const Text(
                    'ذخیره قالب',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final title = titleCtrl.text.trim();
    final desc = descCtrl.text.trim();
    final goal = goalCtrl.text.trim();
    final level = levelCtrl.text.trim();
    final structure = notesCtrl.text.trim();
    titleCtrl.dispose();
    descCtrl.dispose();
    goalCtrl.dispose();
    levelCtrl.dispose();
    notesCtrl.dispose();

    if (saved != true || title.isEmpty) return;
    try {
      await TrainerConsoleService.instance.createTemplate(
        kind: kind,
        title: title,
        description: desc,
        goalTag: goal,
        levelTag: level,
        durationWeeks: weeks,
        payload: <String, dynamic>{
          'notes': structure,
          'sessions': const <Map<String, dynamic>>[],
        },
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ذخیره قالب: $e')),
      );
    }
  }

  Future<void> _assignToStudent(TrainerProgramTemplateModel template) async {
    final p = TrainerConsolePalette.of(context);
    try {
      final roster = await TrainerConsoleService.instance.getClients(
        segment: 'active',
      );
      if (!mounted) return;
      if (roster.items.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'ابتدا حداقل یک شاگرد فعال در لیست خود داشته باشید',
              style: TextStyle(fontFamily: AppTheme.fontFamily),
            ),
          ),
        );
        return;
      }

      final chosen = await showModalBottomSheet<TrainerClientRosterItem>(
        context: context,
        backgroundColor: p.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'تخصیص «${template.title}» به کدام شاگرد؟',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: roster.items.length,
                    separatorBuilder: (_, __) =>
                        Divider(height: 1, color: p.borderSubtle),
                    itemBuilder: (_, i) {
                      final client = roster.items[i];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: TrainerAvatar(
                          name: client.athlete.displayName,
                          imageUrl: client.athlete.avatarUrl,
                          size: 38,
                        ),
                        title: Text(
                          client.athlete.displayName,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: p.textPrimary,
                          ),
                        ),
                        trailing: Icon(
                          LucideIcons.send,
                          size: 16,
                          color: p.accent,
                        ),
                        onTap: () => Navigator.pop(ctx, client),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      if (chosen == null || !mounted) return;
      await TrainerConsoleService.instance.assignTemplate(
        templateId: template.id,
        athleteId: chosen.athlete.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'قالب با موفقیت به ${chosen.athlete.displayName} تخصیص یافت',
            style: const TextStyle(fontFamily: AppTheme.fontFamily),
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در تخصیص قالب: $e')),
      );
    }
  }

  Future<void> _deleteTemplate(TrainerProgramTemplateModel t) async {
    await TrainerConsoleService.instance.deleteTemplate(t.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: TrainerFilterStrip(
                  selected: _kindFilter,
                  onSelected: (v) {
                    SafeSetState.call(this, () => _kindFilter = v);
                    _load();
                  },
                  options: const [
                    TrainerFilterOption(value: 'all', label: 'همه قالب‌ها'),
                    TrainerFilterOption(
                      value: 'workout',
                      label: 'تمرینی',
                      tone: TrainerTone.brand,
                    ),
                    TrainerFilterOption(
                      value: 'meal',
                      label: 'غذایی',
                      tone: TrainerTone.success,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _showCreateTemplateSheet,
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.onAccent,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
                icon: const Icon(LucideIcons.plus, size: 15),
                label: const Text(
                  'قالب جدید',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_loading && _templates.isEmpty)
            const Column(
              children: [
                TrainerSkeletonBox(height: 118, radius: 16),
                SizedBox(height: 10),
                TrainerSkeletonBox(height: 118, radius: 16),
              ],
            )
          else if (_error != null && _templates.isEmpty)
            TrainerErrorPanel(message: _error!, onRetry: _load)
          else if (_templates.isEmpty)
            TrainerEmptyPanel(
              icon: LucideIcons.copyCheck,
              title: 'هنوز قالب برنامه‌ای نساخته‌اید',
              subtitle:
                  'قالب‌های پرتکرار تمرینی و غذایی خود را یک بار ذخیره کنید و با یک کلیک به شاگردان جدید اختصاص دهید.',
              actionLabel: 'ایجاد اولین قالب',
              onAction: _showCreateTemplateSheet,
            )
          else
            for (final t in _templates) ...[
              TrainerPanel(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: p
                                .tone(
                                  t.kind == 'workout'
                                      ? TrainerTone.brand
                                      : TrainerTone.success,
                                )
                                .bg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: SizedBox(
                            width: 36,
                            height: 36,
                            child: Icon(
                              t.kind == 'workout'
                                  ? LucideIcons.dumbbell
                                  : LucideIcons.utensils,
                              size: 17,
                              color: p
                                  .tone(
                                    t.kind == 'workout'
                                        ? TrainerTone.brand
                                        : TrainerTone.success,
                                  )
                                  .fg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t.title,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: p.textPrimary,
                                ),
                              ),
                              if (t.description != null &&
                                  t.description!.isNotEmpty)
                                Text(
                                  t.description!,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 11.5,
                                    color: p.textSecondary,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف قالب',
                          onPressed: () => _deleteTemplate(t),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 16,
                            color: p.tone(TrainerTone.danger).fg,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        TrainerStatusPill(
                          label:
                              '${TrainerConsoleFormat.count(t.durationWeeks)} هفته',
                          tone: TrainerTone.info,
                          compact: true,
                        ),
                        if (t.goalTag != null && t.goalTag!.isNotEmpty)
                          TrainerStatusPill(
                            label: t.goalTag!,
                            tone: TrainerTone.brand,
                            compact: true,
                          ),
                        if (t.levelTag != null && t.levelTag!.isNotEmpty)
                          TrainerStatusPill(
                            label: t.levelTag!,
                            tone: TrainerTone.neutral,
                            compact: true,
                          ),
                        TrainerStatusPill(
                          label:
                              '${TrainerConsoleFormat.count(t.usageCount)} بار تخصیص',
                          tone: TrainerTone.violet,
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () => _assignToStudent(t),
                      style: FilledButton.styleFrom(
                        backgroundColor: p.accentSoft,
                        foregroundColor: p.accent,
                        elevation: 0,
                        side: BorderSide(color: p.accentBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(LucideIcons.userPlus, size: 15),
                      label: const Text(
                        'تخصیص یک‌کلیکی به شاگرد',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}
