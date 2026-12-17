import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class ClientNoteDraft {
  const ClientNoteDraft({
    required this.content,
    required this.category,
    required this.tags,
    required this.isPinned,
  });

  final String content;
  final String category;
  final List<String> tags;
  final bool isPinned;
}

class ClientCheckInDraft {
  const ClientCheckInDraft({
    required this.sleepQuality,
    required this.energyLevel,
    required this.sorenessLevel,
    this.weightKg,
    this.adherenceScore,
    this.notes,
  });

  final double? weightKg;
  final int? adherenceScore;
  final int sleepQuality;
  final int energyLevel;
  final int sorenessLevel;
  final String? notes;
}

String _normalizeNumberText(String raw) {
  const fa = '۰۱۲۳۴۵۶۷۸۹';
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final buf = StringBuffer();
  for (final code in raw.trim().runes) {
    final ch = String.fromCharCode(code);
    final faIdx = fa.indexOf(ch);
    if (faIdx >= 0) {
      buf.write(faIdx);
      continue;
    }
    final arIdx = ar.indexOf(ch);
    if (arIdx >= 0) {
      buf.write(arIdx);
      continue;
    }
    if (ch == '،' || ch == ',' || ch == '٫') {
      buf.write('.');
      continue;
    }
    buf.write(ch);
  }
  return buf.toString();
}

/// Crash-free create/edit modal for private CRM coaching notes.
/// Owns its [TextEditingController]s inside [State.dispose].
class ClientNoteEditorSheet extends StatefulWidget {
  const ClientNoteEditorSheet({super.key, this.initialNote});

  final TrainerClientNoteModel? initialNote;

  static Future<ClientNoteDraft?> show(
    BuildContext context, {
    TrainerClientNoteModel? initialNote,
  }) {
    final p = TrainerConsolePalette.of(context);
    return showModalBottomSheet<ClientNoteDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => ClientNoteEditorSheet(initialNote: initialNote),
    );
  }

  @override
  State<ClientNoteEditorSheet> createState() => _ClientNoteEditorSheetState();
}

class _ClientNoteEditorSheetState extends State<ClientNoteEditorSheet> {
  static const List<String> _categories = <String>[
    'general',
    'injury',
    'goal',
    'nutrition',
    'milestone',
    'reminder',
  ];

  late final TextEditingController _contentCtrl;
  late final TextEditingController _tagsCtrl;
  late String _category;
  late bool _isPinned;
  String? _errorText;

  bool get _isEditing => widget.initialNote != null;

  @override
  void initState() {
    super.initState();
    final note = widget.initialNote;
    _contentCtrl = TextEditingController(text: note?.content ?? '');
    _tagsCtrl = TextEditingController(text: note?.tags.join('، ') ?? '');
    _category = note?.category ?? 'general';
    _isPinned = note?.isPinned ?? false;
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final content = _contentCtrl.text.trim();
    if (content.isEmpty) {
      setState(() => _errorText = 'متن یادداشت نمی‌تواند خالی باشد.');
      return;
    }
    final tags = _tagsCtrl.text
        .split(RegExp(r'[,،]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    Navigator.of(context).pop(
      ClientNoteDraft(
        content: content,
        category: _category,
        tags: tags,
        isPinned: _isPinned,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const SizedBox(width: 40, height: 4),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _isEditing ? 'ویرایش یادداشت خصوصی مربی' : 'یادداشت خصوصی مربی',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _categories.map((c) {
                final active = _category == c;
                final toneColors = p.tone(
                  TrainerConsoleFormat.noteCategoryTone(c),
                );
                return ChoiceChip(
                  selected: active,
                  label: Text(
                    TrainerConsoleFormat.noteCategoryLabel(c),
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: active ? toneColors.fg : p.textSecondary,
                    ),
                  ),
                  selectedColor: toneColors.bg,
                  backgroundColor: p.surfaceElevated,
                  side: BorderSide(
                    color: active ? toneColors.border : p.border,
                  ),
                  onSelected: (_) => setState(() => _category = c),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _contentCtrl,
              maxLines: 4,
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 13,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'نکته مربیگری، آسیب، محدودیت حرکتی یا یادآوری...',
                errorText: _errorText,
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tagsCtrl,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 12.5,
                color: p.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'تگ‌ها با ویرگول (مثلاً: زانو، مسابقه، کاهش‌وزن)',
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: p.border),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              value: _isPinned,
              contentPadding: EdgeInsets.zero,
              title: Text(
                'سنجاق در بالای پرونده شاگرد',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12.5,
                  color: p.textPrimary,
                ),
              ),
              onChanged: (v) => setState(() => _isPinned = v),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(LucideIcons.check, size: 16),
              label: Text(
                _isEditing ? 'به‌روزرسانی یادداشت' : 'ذخیره یادداشت',
                style: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crash-free trainer-logged weekly check-in modal with Persian digit normalization.
class ClientCheckInEditorSheet extends StatefulWidget {
  const ClientCheckInEditorSheet({super.key, this.initialWeight});

  final double? initialWeight;

  static Future<ClientCheckInDraft?> show(
    BuildContext context, {
    double? initialWeight,
  }) {
    final p = TrainerConsolePalette.of(context);
    return showModalBottomSheet<ClientCheckInDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => ClientCheckInEditorSheet(initialWeight: initialWeight),
    );
  }

  @override
  State<ClientCheckInEditorSheet> createState() =>
      _ClientCheckInEditorSheetState();
}

class _ClientCheckInEditorSheetState extends State<ClientCheckInEditorSheet> {
  late final TextEditingController _weightCtrl;
  late final TextEditingController _adherenceCtrl;
  late final TextEditingController _notesCtrl;
  int _sleep = 4;
  int _energy = 4;
  int _soreness = 2;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: widget.initialWeight != null
          ? widget.initialWeight!.toStringAsFixed(1)
          : '',
    );
    _adherenceCtrl = TextEditingController(text: '85');
    _notesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _adherenceCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final rawWeight = _normalizeNumberText(_weightCtrl.text);
    double? weight;
    if (rawWeight.isNotEmpty) {
      weight = double.tryParse(rawWeight);
      if (weight == null || weight < 20 || weight > 300) {
        setState(() => _errorText = 'وزن معتبر (۲۰ تا ۳۰۰ کیلوگرم) وارد کنید.');
        return;
      }
    }

    final rawAdherence = _normalizeNumberText(_adherenceCtrl.text);
    int? adherence;
    if (rawAdherence.isNotEmpty) {
      final parsed = double.tryParse(rawAdherence)?.round();
      if (parsed == null || parsed < 0 || parsed > 100) {
        setState(() => _errorText = 'پایبندی باید عددی بین ۰ تا ۱۰۰ باشد.');
        return;
      }
      adherence = parsed;
    }

    final notes = _notesCtrl.text.trim();
    Navigator.of(context).pop(
      ClientCheckInDraft(
        weightKg: weight,
        adherenceScore: adherence,
        sleepQuality: _sleep,
        energyLevel: _energy,
        sorenessLevel: _soreness,
        notes: notes.isEmpty ? null : notes,
      ),
    );
  }

  Widget _scoreSlider(
    TrainerConsolePalette p, {
    required String label,
    required int value,
    required ValueChanged<int> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 105,
          child: Text(
            '$label: ${TrainerConsoleFormat.count(value)}/۵',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: p.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            activeColor: p.accent,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.border,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: const SizedBox(width: 40, height: 4),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'ثبت چک‌این هفتگی شاگرد',
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (_errorText != null) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _errorText!,
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.tone(TrainerTone.danger).fg,
                  ),
                ),
              ),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _weightCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) {
                      if (_errorText != null) setState(() => _errorText = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'وزن (کیلوگرم)',
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _adherenceCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) {
                      if (_errorText != null) setState(() => _errorText = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'پایبندی (۰ تا ۱۰۰٪)',
                      filled: true,
                      fillColor: p.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _scoreSlider(
              p,
              label: 'کیفیت خواب',
              value: _sleep,
              onChanged: (v) => setState(() => _sleep = v),
            ),
            _scoreSlider(
              p,
              label: 'سطح انرژی',
              value: _energy,
              onChanged: (v) => setState(() => _energy = v),
            ),
            _scoreSlider(
              p,
              label: 'کوفتگی عضلانی',
              value: _soreness,
              onChanged: (v) => setState(() => _soreness = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'جمع‌بندی هفته و نکات جلسه بعد...',
                filled: true,
                fillColor: p.surfaceElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: p.accent,
                foregroundColor: p.onAccent,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(LucideIcons.checkCheck, size: 16),
              label: const Text(
                'ثبت چک‌این',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
