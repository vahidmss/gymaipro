import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/workout_log/widgets/workout_pro_modals.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:uuid/uuid.dart';

String _normalizeDigits(String raw) {
  return raw
      .replaceAll('۰', '0')
      .replaceAll('۱', '1')
      .replaceAll('۲', '2')
      .replaceAll('۳', '3')
      .replaceAll('۴', '4')
      .replaceAll('۵', '5')
      .replaceAll('۶', '6')
      .replaceAll('۷', '7')
      .replaceAll('۸', '8')
      .replaceAll('۹', '9')
      .replaceAll('٬', '')
      .replaceAll(',', '')
      .trim();
}

int _parsePositiveInt(String raw, [int fallback = 0]) {
  final n = int.tryParse(_normalizeDigits(raw));
  return (n == null || n < 0) ? fallback : n;
}

class _TemplateExerciseDraft {
  _TemplateExerciseDraft({
    required this.exerciseId,
    required this.name,
    this.setsCount = 3,
    this.reps = 10,
    this.restSeconds = 90,
  });

  final int exerciseId;
  final String name;
  int setsCount;
  int reps;
  int restSeconds;

  Map<String, dynamic> toWorkoutExerciseJson() {
    return <String, dynamic>{
      'id': const Uuid().v4(),
      'type': 'normal',
      'exercise_id': exerciseId,
      'tag': name,
      'style': 'sets_reps',
      'rest_seconds': restSeconds,
      'sets': List.generate(
        setsCount.clamp(1, 10),
        (_) => <String, dynamic>{'reps': reps.clamp(1, 100), 'weight': 0},
      ),
    };
  }
}

class _TemplateDayDraft {
  _TemplateDayDraft({
    required this.dayTitle,
    List<_TemplateExerciseDraft>? exercises,
  }) : exercises = exercises ?? <_TemplateExerciseDraft>[];

  String dayTitle;
  final List<_TemplateExerciseDraft> exercises;

  Map<String, dynamic> toWorkoutSessionJson() {
    return <String, dynamic>{
      'id': const Uuid().v4(),
      'day': dayTitle,
      'exercises': exercises.map((e) => e.toWorkoutExerciseJson()).toList(),
    };
  }
}

/// شیت امن و بدون کرش ساخت / ویرایش قالب تمرینی و غذایی واقعی.
/// تمام کنترلرها داخل State همین ویجت مدیریت و تنها در State.dispose() آزاد می‌شوند.
class TrainerTemplateEditorSheet extends StatefulWidget {
  const TrainerTemplateEditorSheet({
    super.key,
    this.initialTemplate,
  });

  final TrainerProgramTemplateModel? initialTemplate;

  static Future<bool?> show(
    BuildContext context, {
    TrainerProgramTemplateModel? initialTemplate,
  }) {
    final p = TrainerConsolePalette.of(context);
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TrainerTemplateEditorSheet(
        initialTemplate: initialTemplate,
      ),
    );
  }

  @override
  State<TrainerTemplateEditorSheet> createState() =>
      _TrainerTemplateEditorSheetState();
}

class _TrainerTemplateEditorSheetState
    extends State<TrainerTemplateEditorSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _goalCtrl;
  late final TextEditingController _levelCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _calCtrl;
  late final TextEditingController _proCtrl;
  late final TextEditingController _carbCtrl;
  late final TextEditingController _fatCtrl;

  late String _kind;
  late int _weeks;
  late List<_TemplateDayDraft> _workoutDays;
  bool _saving = false;
  String? _validationError;

  bool get _isEditing => widget.initialTemplate != null;

  @override
  void initState() {
    super.initState();
    final t = widget.initialTemplate;
    final payload = t?.payload ?? const <String, dynamic>{};

    _kind = t?.kind ?? 'workout';
    _weeks = (t?.durationWeeks ?? 4).clamp(1, 16);
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _descCtrl = TextEditingController(text: t?.description ?? '');
    _goalCtrl = TextEditingController(text: t?.goalTag ?? 'عضله‌سازی');
    _levelCtrl = TextEditingController(text: t?.levelTag ?? 'متوسط');
    _notesCtrl = TextEditingController(
      text: payload['notes']?.toString() ?? '',
    );
    _calCtrl = TextEditingController(
      text: (payload['target_calories'] ?? 2200).toString(),
    );
    _proCtrl = TextEditingController(
      text: (payload['target_protein'] ?? 150).toString(),
    );
    _carbCtrl = TextEditingController(
      text: (payload['target_carbs'] ?? 240).toString(),
    );
    _fatCtrl = TextEditingController(
      text: (payload['target_fat'] ?? 65).toString(),
    );
    _workoutDays = _parseWorkoutDays(payload);
  }

  List<_TemplateDayDraft> _parseWorkoutDays(Map<String, dynamic> payload) {
    final rawSessions = payload['sessions'];
    if (rawSessions is List && rawSessions.isNotEmpty) {
      final parsed = <_TemplateDayDraft>[];
      for (final raw in rawSessions) {
        if (raw is! Map) continue;
        final dayTitle = raw['day']?.toString().trim() ?? 'روز تمرینی';
        final rawEx = raw['exercises'];
        final exercises = <_TemplateExerciseDraft>[];
        if (rawEx is List) {
          for (final ex in rawEx) {
            if (ex is! Map) continue;
            final id = (ex['exercise_id'] as num?)?.toInt() ?? 0;
            if (id <= 0) continue;
            final name = ex['tag']?.toString().trim() ?? 'حرکت #$id';
            final setsList = ex['sets'] is List ? ex['sets'] as List : const <dynamic>[];
            final firstSet =
                setsList.isNotEmpty && setsList.first is Map
                    ? setsList.first as Map
                    : const <String, dynamic>{};
            exercises.add(
              _TemplateExerciseDraft(
                exerciseId: id,
                name: name,
                setsCount: setsList.isEmpty ? 3 : setsList.length,
                reps: (firstSet['reps'] as num?)?.toInt() ?? 10,
                restSeconds: (ex['rest_seconds'] as num?)?.toInt() ?? 90,
              ),
            );
          }
        }
        parsed.add(_TemplateDayDraft(dayTitle: dayTitle, exercises: exercises));
      }
      if (parsed.isNotEmpty) return parsed;
    }
    return <_TemplateDayDraft>[
      _TemplateDayDraft(dayTitle: 'روز ۱: بالاتنه'),
      _TemplateDayDraft(dayTitle: 'روز ۲: پایین‌تنه'),
    ];
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _goalCtrl.dispose();
    _levelCtrl.dispose();
    _notesCtrl.dispose();
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    super.dispose();
  }

  Future<void> _addExerciseToDay(int dayIndex) async {
    FocusScope.of(context).unfocus();
    final picked = await FreeWorkoutExercisePickerSheet.show(context);
    if (picked == null || !mounted) return;
    setState(() {
      _workoutDays[dayIndex].exercises.add(
        _TemplateExerciseDraft(
          exerciseId: picked.id,
          name: picked.name,
        ),
      );
    });
  }

  void _addWorkoutDay() {
    setState(() {
      _workoutDays.add(
        _TemplateDayDraft(
          dayTitle: 'روز ${TrainerConsoleFormat.count(_workoutDays.length + 1)}',
        ),
      );
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _validationError = 'لطفاً عنوان قالب را وارد کنید');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _validationError = null;
    });

    final payload = _kind == 'workout'
        ? <String, dynamic>{
            'notes': _notesCtrl.text.trim(),
            'sessions': _workoutDays
                .map((d) => d.toWorkoutSessionJson())
                .toList(),
          }
        : <String, dynamic>{
            'notes': _notesCtrl.text.trim(),
            'target_calories': _parsePositiveInt(_calCtrl.text, 2200),
            'target_protein': _parsePositiveInt(_proCtrl.text, 150),
            'target_carbs': _parsePositiveInt(_carbCtrl.text, 240),
            'target_fat': _parsePositiveInt(_fatCtrl.text, 65),
            'days': <Map<String, dynamic>>[
              <String, dynamic>{
                'day_of_week': 0,
                'comment': _notesCtrl.text.trim(),
                'items': const <Map<String, dynamic>>[],
              },
            ],
          };

    try {
      if (_isEditing) {
        await TrainerConsoleService.instance.updateTemplate(
          templateId: widget.initialTemplate!.id,
          title: title,
          description: _descCtrl.text.trim(),
          goalTag: _goalCtrl.text.trim(),
          levelTag: _levelCtrl.text.trim(),
          durationWeeks: _weeks,
          payload: payload,
        );
      } else {
        await TrainerConsoleService.instance.createTemplate(
          kind: _kind,
          title: title,
          description: _descCtrl.text.trim(),
          goalTag: _goalCtrl.text.trim(),
          levelTag: _levelCtrl.text.trim(),
          durationWeeks: _weeks,
          payload: payload,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _validationError = 'خطا در ذخیره قالب: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.88,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Icon(
                      _kind == 'workout'
                          ? LucideIcons.dumbbell
                          : LucideIcons.utensils,
                      color: p.accent,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isEditing ? 'ویرایش قالب برنامه' : 'ساخت قالب برنامه جدید',
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: Icon(LucideIcons.x, size: 18, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: p.borderSubtle),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_isEditing) ...[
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
                          selected: {_kind},
                          onSelectionChanged: (s) =>
                              setState(() => _kind = s.first),
                        ),
                        const SizedBox(height: 12),
                      ],
                      if (_validationError != null) ...[
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.tone(TrainerTone.danger).bg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: p.tone(TrainerTone.danger).border,
                            ),
                          ),
                          child: Text(
                            _validationError!,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              color: p.tone(TrainerTone.danger).fg,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      TextField(
                        controller: _titleCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'عنوان قالب *',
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
                              controller: _goalCtrl,
                              textInputAction: TextInputAction.next,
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
                              controller: _levelCtrl,
                              textInputAction: TextInputAction.next,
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
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'مدت قالب: ${TrainerConsoleFormat.count(_weeks)} هفته',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: p.textSecondary,
                            ),
                          ),
                          Expanded(
                            child: Slider(
                              value: _weeks.toDouble(),
                              min: 1,
                              max: 16,
                              divisions: 15,
                              activeColor: p.accent,
                              onChanged: (v) =>
                                  setState(() => _weeks = v.round()),
                            ),
                          ),
                        ],
                      ),
                      TextField(
                        controller: _descCtrl,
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
                      const SizedBox(height: 12),
                      if (_kind == 'workout')
                        _buildWorkoutDaysSection(p)
                      else
                        _buildMealTargetsSection(p),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notesCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: 'دستورالعمل اجرایی و نکات مربی',
                          hintText:
                              'نحوه گرم‌کردن، ریتم اجرا، یا راهنمای جایگزینی غذاها...',
                          filled: true,
                          fillColor: p.surfaceElevated,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: _saving
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.onAccent,
                            ),
                          )
                        : const Icon(LucideIcons.save, size: 16),
                    label: Text(
                      _isEditing ? 'ذخیره تغییرات قالب' : 'ذخیره قالب',
                      style: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontWeight: FontWeight.w800,
                      ),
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

  Widget _buildWorkoutDaysSection(TrainerConsolePalette p) {
    return TrainerPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'ساختار جلسات و حرکات (${TrainerConsoleFormat.count(_workoutDays.length)} روز)',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _addWorkoutDay,
                icon: const Icon(LucideIcons.plus, size: 14),
                label: const Text('روز جدید'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < _workoutDays.length; i++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _workoutDays[i].dayTitle,
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _addExerciseToDay(i),
                        icon: Icon(LucideIcons.plusCircle, size: 14, color: p.accent),
                        label: Text(
                          'افزودن حرکت',
                          style: TextStyle(
                            fontFamily: AppTheme.fontFamily,
                            fontSize: 11.5,
                            color: p.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (_workoutDays.length > 1)
                        IconButton(
                          tooltip: 'حذف روز',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _workoutDays.removeAt(i)),
                          icon: Icon(
                            LucideIcons.trash2,
                            size: 15,
                            color: p.tone(TrainerTone.danger).fg,
                          ),
                        ),
                    ],
                  ),
                  if (_workoutDays[i].exercises.isEmpty)
                    Text(
                      'هنوز حرکتی برای این روز انتخاب نشده است',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11,
                        color: p.textTertiary,
                      ),
                    )
                  else
                    for (var j = 0; j < _workoutDays[i].exercises.length; j++)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _workoutDays[i].exercises[j].name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: p.textPrimary,
                                ),
                              ),
                            ),
                            _MiniCounter(
                              label: 'ست',
                              value: _workoutDays[i].exercises[j].setsCount,
                              onDelta: (d) => setState(() {
                                _workoutDays[i].exercises[j].setsCount =
                                    (_workoutDays[i].exercises[j].setsCount + d)
                                        .clamp(1, 10);
                              }),
                            ),
                            const SizedBox(width: 6),
                            _MiniCounter(
                              label: 'تکرار',
                              value: _workoutDays[i].exercises[j].reps,
                              onDelta: (d) => setState(() {
                                _workoutDays[i].exercises[j].reps =
                                    (_workoutDays[i].exercises[j].reps + d)
                                        .clamp(1, 50);
                              }),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints.tightFor(
                                width: 26,
                                height: 26,
                              ),
                              onPressed: () => setState(
                                () => _workoutDays[i].exercises.removeAt(j),
                              ),
                              icon: Icon(
                                LucideIcons.x,
                                size: 14,
                                color: p.textTertiary,
                              ),
                            ),
                          ],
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

  Widget _buildMealTargetsSection(TrainerConsolePalette p) {
    return TrainerPanel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'اهداف روزانه کالری و ماکروها',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _calCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'کالری (kcal)',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _proCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'پروتئین (g)',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _carbCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'کربوهیدرات (g)',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _fatCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'چربی (g)',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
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

class _MiniCounter extends StatelessWidget {
  const _MiniCounter({
    required this.label,
    required this.value,
    required this.onDelta,
  });

  final String label;
  final int value;
  final ValueChanged<int> onDelta;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => onDelta(-1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text('-', style: TextStyle(color: p.textSecondary, fontWeight: FontWeight.w900)),
            ),
          ),
          Text(
            '${TrainerConsoleFormat.count(value)} $label',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          InkWell(
            onTap: () => onDelta(1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text('+', style: TextStyle(color: p.accent, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }
}

/// شیت مشترک و بدون کرش برای تخصیص قالب به شاگرد (قابل استفاده از تب قالب‌ها، Client 360 و سفارش‌ها).
class TrainerAssignTemplateSheet extends StatefulWidget {
  const TrainerAssignTemplateSheet({
    super.key,
    this.fixedTemplate,
    this.fixedAthleteId,
    this.fixedAthleteName,
    this.preferredKind,
    this.subscriptionId,
  });

  final TrainerProgramTemplateModel? fixedTemplate;
  final String? fixedAthleteId;
  final String? fixedAthleteName;
  final String? preferredKind;
  final String? subscriptionId;

  static Future<bool?> showForTemplate(
    BuildContext context, {
    required TrainerProgramTemplateModel template,
  }) {
    final p = TrainerConsolePalette.of(context);
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TrainerAssignTemplateSheet(fixedTemplate: template),
    );
  }

  static Future<bool?> showForClient(
    BuildContext context, {
    required String athleteId,
    required String athleteName,
    String? preferredKind,
    String? subscriptionId,
  }) {
    final p = TrainerConsolePalette.of(context);
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => TrainerAssignTemplateSheet(
        fixedAthleteId: athleteId,
        fixedAthleteName: athleteName,
        preferredKind: preferredKind,
        subscriptionId: subscriptionId,
      ),
    );
  }

  @override
  State<TrainerAssignTemplateSheet> createState() =>
      _TrainerAssignTemplateSheetState();
}

class _TrainerAssignTemplateSheetState
    extends State<TrainerAssignTemplateSheet> {
  final TextEditingController _customTitleCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<TrainerClientRosterItem> _clients = const [];
  List<TrainerProgramTemplateModel> _templates = const [];
  TrainerClientRosterItem? _selectedClient;
  TrainerProgramTemplateModel? _selectedTemplate;

  bool get _pickClientMode => widget.fixedTemplate != null;

  @override
  void initState() {
    super.initState();
    _selectedTemplate = widget.fixedTemplate;
    if (widget.fixedTemplate != null) {
      _customTitleCtrl.text = widget.fixedTemplate!.title;
    }
    _loadOptions();
  }

  @override
  void dispose() {
    _customTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      if (_pickClientMode) {
        final roster = await TrainerConsoleService.instance.getClients(
          segment: 'active',
        );
        if (!mounted) return;
        setState(() {
          _clients = roster.items;
          _loading = false;
        });
      } else {
        final list = await TrainerConsoleService.instance.getTemplates(
          kind: widget.preferredKind,
        );
        if (!mounted) return;
        setState(() {
          _templates = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'خطا در بارگذاری اطلاعات: $e';
        _loading = false;
      });
    }
  }

  Future<void> _assign() async {
    final template = _selectedTemplate;
    final athleteId = widget.fixedAthleteId ?? _selectedClient?.athlete.id;
    if (template == null || athleteId == null || athleteId.isEmpty || _submitting) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      await TrainerConsoleService.instance.assignTemplate(
        templateId: template.id,
        athleteId: athleteId,
        customTitle: _customTitleCtrl.text.trim().isNotEmpty
            ? _customTitleCtrl.text.trim()
            : null,
        subscriptionId: widget.subscriptionId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'خطا در تخصیص قالب: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.78,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _pickClientMode
                      ? 'تخصیص «${widget.fixedTemplate!.title}» به شاگرد'
                      : 'انتخاب قالب برای ${widget.fixedAthleteName ?? 'شاگرد'}',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _customTitleCtrl,
                  decoration: InputDecoration(
                    labelText: 'عنوان دلخواه برنامه برای شاگرد (اختیاری)',
                    filled: true,
                    fillColor: p.surfaceElevated,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        color: p.tone(TrainerTone.danger).fg,
                      ),
                    ),
                  ),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: CircularProgressIndicator(color: AppTheme.goldColor),
                    ),
                  )
                else if (_pickClientMode && _clients.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'ابتدا حداقل یک شاگرد فعال در لیست خود داشته باشید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        color: p.textSecondary,
                      ),
                    ),
                  )
                else if (!_pickClientMode && _templates.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'هنوز قالبی در این دسته نساخته‌اید. ابتدا از بخش محتوا و قالب‌ها یک قالب بسازید.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        color: p.textSecondary,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      itemCount:
                          _pickClientMode ? _clients.length : _templates.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: p.borderSubtle),
                      itemBuilder: (_, i) {
                        if (_pickClientMode) {
                          final client = _clients[i];
                          final selected =
                              _selectedClient?.athlete.id == client.athlete.id;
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
                              selected
                                  ? LucideIcons.checkCircle2
                                  : LucideIcons.circle,
                              color: selected ? p.accent : p.textTertiary,
                              size: 18,
                            ),
                            onTap: () =>
                                setState(() => _selectedClient = client),
                          );
                        }
                        final tpl = _templates[i];
                        final selected = _selectedTemplate?.id == tpl.id;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            tpl.kind == 'workout'
                                ? LucideIcons.dumbbell
                                : LucideIcons.utensils,
                            color: p.accent,
                            size: 18,
                          ),
                          title: Text(
                            tpl.title,
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            '${TrainerConsoleFormat.count(tpl.durationWeeks)} هفته${tpl.goalTag != null ? ' · ${tpl.goalTag}' : ''}',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 11,
                              color: p.textSecondary,
                            ),
                          ),
                          trailing: Icon(
                            selected
                                ? LucideIcons.checkCircle2
                                : LucideIcons.circle,
                            color: selected ? p.accent : p.textTertiary,
                            size: 18,
                          ),
                          onTap: () => setState(() {
                            _selectedTemplate = tpl;
                            if (_customTitleCtrl.text.trim().isEmpty) {
                              _customTitleCtrl.text = tpl.title;
                            }
                          }),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: (_submitting ||
                          _selectedTemplate == null ||
                          (widget.fixedAthleteId == null &&
                              _selectedClient == null))
                      ? null
                      : _assign,
                  style: FilledButton.styleFrom(
                    backgroundColor: p.accent,
                    foregroundColor: p.onAccent,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: _submitting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.onAccent,
                          ),
                        )
                      : const Icon(LucideIcons.send, size: 16),
                  label: Text(
                    widget.subscriptionId != null
                        ? 'تخصیص قالب و تکمیل سفارش'
                        : 'تخصیص به شاگرد',
                    style: const TextStyle(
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
  }
}
