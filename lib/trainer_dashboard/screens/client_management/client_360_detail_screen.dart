import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_360_tabs.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Client 360 Coaching Hub modeled after Niventa's `ManagementMemberDetailPage`.
class Client360DetailScreen extends StatefulWidget {
  const Client360DetailScreen({
    required this.athleteId,
    required this.athleteName,
    super.key,
  });

  final String athleteId;
  final String athleteName;

  @override
  State<Client360DetailScreen> createState() => _Client360DetailScreenState();
}

class _Client360DetailScreenState extends State<Client360DetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _loading = true;
  String? _error;
  Client360Overview? _overview;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    SafeSetState.call(this, () {
      _loading = true;
      _error = null;
    });
    try {
      final data = await TrainerConsoleService.instance.getClientOverview(
        widget.athleteId,
      );
      SafeSetState.call(this, () {
        _overview = data;
        _loading = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _error = 'خطا در بارگذاری پرونده ۳۶۰ درجه شاگرد';
        _loading = false;
      });
    }
  }

  void _openWorkoutBuilder({String? programId}) {
    Navigator.of(context)
        .pushNamed(
          '/workout-program-builder',
          arguments: <String, dynamic>{
            'programId': programId,
            'targetUserId': widget.athleteId,
            'targetUserName': _overview?.athlete.displayName ?? widget.athleteName,
          },
        )
        .then((_) => _load());
  }

  void _openMealBuilder({String? planId}) {
    Navigator.of(context)
        .pushNamed(
          '/meal-plan-builder',
          arguments: <String, dynamic>{
            'planId': planId,
            'targetUserId': widget.athleteId,
            'targetUserName': _overview?.athlete.displayName ?? widget.athleteName,
          },
        )
        .then((_) => _load());
  }

  void _openChat() {
    Navigator.of(context).pushNamed(
      '/chat',
      arguments: <String, dynamic>{
        'otherUserId': widget.athleteId,
        'otherUserName': _overview?.athlete.displayName ?? widget.athleteName,
      },
    );
  }

  Future<void> _showAddNoteSheet() async {
    final p = TrainerConsolePalette.of(context);
    final contentCtrl = TextEditingController();
    final tagsCtrl = TextEditingController();
    var category = 'general';
    var isPinned = false;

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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'یادداشت خصوصی مربی',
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
                children: const [
                  'general',
                  'injury',
                  'goal',
                  'nutrition',
                  'milestone',
                  'reminder',
                ].map((c) {
                  final active = category == c;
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
                    onSelected: (_) => setModalState(() => category = c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: contentCtrl,
                maxLines: 4,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  color: p.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'نکته مربیگری، آسیب، محدودیت حرکتی یا یادآوری...',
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
                controller: tagsCtrl,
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
                value: isPinned,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'سنجاق در بالای پرونده شاگرد',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 12.5,
                    color: p.textPrimary,
                  ),
                ),
                onChanged: (v) => setModalState(() => isPinned = v),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () {
                  if (contentCtrl.text.trim().isEmpty) return;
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
                icon: const Icon(LucideIcons.check, size: 16),
                label: const Text(
                  'ذخیره یادداشت',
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
    );

    final text = contentCtrl.text.trim();
    final tags = tagsCtrl.text
        .split(RegExp(r'[,،]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    contentCtrl.dispose();
    tagsCtrl.dispose();

    if (saved != true || text.isEmpty) return;
    try {
      await TrainerConsoleService.instance.createClientNote(
        athleteId: widget.athleteId,
        content: text,
        category: category,
        tags: tags,
        isPinned: isPinned,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ذخیره یادداشت: $e')),
      );
    }
  }

  Future<void> _showAddCheckInSheet() async {
    final p = TrainerConsolePalette.of(context);
    final weightCtrl = TextEditingController(
      text: _overview?.athlete.weight?.toStringAsFixed(1) ?? '',
    );
    final adherenceCtrl = TextEditingController(text: '85');
    final notesCtrl = TextEditingController();
    var sleep = 4;
    var energy = 4;
    var soreness = 2;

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
                  'ثبت چک‌این هفتگی شاگرد',
                  style: TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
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
                        controller: adherenceCtrl,
                        keyboardType: TextInputType.number,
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
                  value: sleep,
                  onChanged: (v) => setModalState(() => sleep = v),
                ),
                _scoreSlider(
                  p,
                  label: 'سطح انرژی',
                  value: energy,
                  onChanged: (v) => setModalState(() => energy = v),
                ),
                _scoreSlider(
                  p,
                  label: 'کوفتگی عضلانی',
                  value: soreness,
                  onChanged: (v) => setModalState(() => soreness = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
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
                  onPressed: () => Navigator.pop(ctx, true),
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
        ),
      ),
    );

    final weight = double.tryParse(weightCtrl.text.trim());
    final adherence = int.tryParse(adherenceCtrl.text.trim());
    final notes = notesCtrl.text.trim();
    weightCtrl.dispose();
    adherenceCtrl.dispose();
    notesCtrl.dispose();

    if (saved != true) return;
    try {
      await TrainerConsoleService.instance.createCheckInForClient(
        athleteId: widget.athleteId,
        weightKg: weight,
        sleepQuality: sleep,
        energyLevel: energy,
        sorenessLevel: soreness,
        adherenceScore: adherence?.clamp(0, 100),
        notes: notes.isEmpty ? null : notes,
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ثبت چک‌این: $e')),
      );
    }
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

  Future<void> _reviewCheckIn(TrainerCheckInModel ci) async {
    final p = TrainerConsolePalette.of(context);
    final ctrl = TextEditingController(text: ci.trainerFeedback ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        title: const Text(
          'بازخورد چک‌این',
          style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 15),
        ),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'بازخورد خود را بنویسید...'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ذخیره'),
          ),
        ],
      ),
    );
    final feedback = ctrl.text.trim();
    ctrl.dispose();
    if (ok != true) return;
    await TrainerConsoleService.instance.reviewCheckIn(
      checkInId: ci.id,
      feedback: feedback,
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final overview = _overview;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'پرونده ۳۶۰ · ${overview?.athlete.displayName ?? widget.athleteName}',
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _load,
            icon: Icon(LucideIcons.refreshCw, size: 18, color: p.textSecondary),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: p.border),
        ),
      ),
      body: _loading && overview == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && overview == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: TrainerErrorPanel(message: _error!, onRetry: _load),
                  ),
                )
              : overview == null
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        _buildIdentityHeader(p, overview),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: p.surface,
                            border: Border(
                              bottom: BorderSide(color: p.border),
                            ),
                          ),
                          child: TabBar(
                            controller: _tabController,
                            labelColor: p.accent,
                            unselectedLabelColor: p.textSecondary,
                            indicatorColor: p.accent,
                            labelStyle: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                            unselectedLabelStyle: const TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            tabs: const [
                              Tab(text: 'نمای کلی'),
                              Tab(text: 'برنامه و چک‌این'),
                              Tab(text: 'محرمانه و یادداشت'),
                              Tab(text: 'اشتراک‌ها'),
                            ],
                          ),
                        ),
                        Expanded(
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              Client360OverviewTab(
                                overview: overview,
                                onAddNote: _showAddNoteSheet,
                              ),
                              Client360ProgramsTab(
                                overview: overview,
                                onCreateWorkout: _openWorkoutBuilder,
                                onCreateMeal: _openMealBuilder,
                                onEditWorkout: (id) =>
                                    _openWorkoutBuilder(programId: id),
                                onEditMeal: (id) => _openMealBuilder(planId: id),
                                onAddCheckIn: _showAddCheckInSheet,
                                onReviewCheckIn: _reviewCheckIn,
                              ),
                              Client360NotesAndConfidentialTab(
                                overview: overview,
                                onAddNote: _showAddNoteSheet,
                                onTogglePin: (note) async {
                                  await TrainerConsoleService.instance
                                      .updateClientNote(
                                    noteId: note.id,
                                    isPinned: !note.isPinned,
                                  );
                                  await _load();
                                },
                                onDeleteNote: (note) async {
                                  await TrainerConsoleService.instance
                                      .deleteClientNote(note.id);
                                  await _load();
                                },
                              ),
                              Client360SubscriptionsTab(overview: overview),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }

  Widget _buildIdentityHeader(
    TrainerConsolePalette p,
    Client360Overview overview,
  ) {
    final ath = overview.athlete;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.borderSubtle)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          children: [
            Row(
              children: [
                TrainerAvatar(
                  name: ath.displayName,
                  imageUrl: ath.avatarUrl,
                  size: 50,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ath.displayName,
                        style: TextStyle(
                          fontFamily: AppTheme.fontFamily,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (ath.username != null)
                            Text(
                              '@${ath.username}',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 11.5,
                                color: p.textSecondary,
                              ),
                            ),
                          TrainerStatusPill(
                            label:
                                'استریک ${TrainerConsoleFormat.count(ath.streakDays)} روز',
                            tone: TrainerTone.brand,
                            compact: true,
                          ),
                          if (ath.league != null)
                            TrainerStatusPill(
                              label: 'لیگ ${ath.league}',
                              tone: TrainerTone.info,
                              compact: true,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _openWorkoutBuilder,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.accent,
                      foregroundColor: p.onAccent,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.dumbbell, size: 15),
                    label: const Text(
                      'برنامه تمرینی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _openMealBuilder,
                    style: FilledButton.styleFrom(
                      backgroundColor: p.tone(TrainerTone.success).bg,
                      foregroundColor: p.tone(TrainerTone.success).fg,
                      elevation: 0,
                      side: BorderSide(
                        color: p.tone(TrainerTone.success).border,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(LucideIcons.utensils, size: 15),
                    label: const Text(
                      'برنامه غذایی',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                IconButton.filledTonal(
                  tooltip: 'گفتگو با شاگرد',
                  onPressed: _openChat,
                  style: IconButton.styleFrom(
                    backgroundColor: p.surfaceElevated,
                    foregroundColor: p.accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: p.border),
                    ),
                  ),
                  icon: const Icon(LucideIcons.messageCircle, size: 18),
                ),
                const SizedBox(width: 5),
                IconButton.filledTonal(
                  tooltip: 'ثبت چک‌این',
                  onPressed: _showAddCheckInSheet,
                  style: IconButton.styleFrom(
                    backgroundColor: p.surfaceElevated,
                    foregroundColor: p.tone(TrainerTone.violet).fg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: p.border),
                    ),
                  ),
                  icon: const Icon(LucideIcons.clipboardCheck, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
