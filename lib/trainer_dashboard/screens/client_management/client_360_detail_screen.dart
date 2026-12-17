import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_360_sheets.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_360_tabs.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/widgets/trainer_checkin_review_sheet.dart';
import 'package:gymaipro/trainer_dashboard/widgets/trainer_template_editor_sheet.dart';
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

  String? _findPendingSubscriptionId({required bool isDiet}) {
    final subs = _overview?.subscriptions ?? const <ClientSubscriptionBrief>[];
    for (final sub in subs) {
      if (sub.programStatus == 'completed') continue;
      if (sub.serviceType == 'consulting') continue;
      if (isDiet &&
          (sub.serviceType == 'diet' || sub.serviceType == 'package')) {
        return sub.id;
      }
      if (!isDiet &&
          (sub.serviceType == 'training' || sub.serviceType == 'package')) {
        return sub.id;
      }
    }
    return null;
  }

  void _openWorkoutBuilder({String? programId}) {
    final pendingSubId = programId == null
        ? _findPendingSubscriptionId(isDiet: false)
        : null;
    Navigator.of(context)
        .pushNamed(
          '/workout-program-builder',
          arguments: <String, dynamic>{
            'programId': programId,
            'targetUserId': widget.athleteId,
            'targetUserName': _overview?.athlete.displayName ?? widget.athleteName,
            if (pendingSubId != null) 'subscriptionId': pendingSubId,
          },
        )
        .then((_) => _load());
  }

  void _openMealBuilder({String? planId}) {
    final pendingSubId = planId == null
        ? _findPendingSubscriptionId(isDiet: true)
        : null;
    Navigator.of(context)
        .pushNamed(
          '/meal-plan-builder',
          arguments: <String, dynamic>{
            'planId': planId,
            'targetUserId': widget.athleteId,
            'targetUserName': _overview?.athlete.displayName ?? widget.athleteName,
            if (pendingSubId != null) 'subscriptionId': pendingSubId,
          },
        )
        .then((_) => _load());
  }

  Future<void> _assignFromTemplate() async {
    final subId =
        _findPendingSubscriptionId(isDiet: false) ??
        _findPendingSubscriptionId(isDiet: true);
    final ok = await TrainerAssignTemplateSheet.showForClient(
      context,
      athleteId: widget.athleteId,
      athleteName: _overview?.athlete.displayName ?? widget.athleteName,
      subscriptionId: subId,
    );
    if (ok == true && mounted) {
      await _load();
    }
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

  Future<void> _showNoteEditorSheet({TrainerClientNoteModel? note}) async {
    final draft = await ClientNoteEditorSheet.show(
      context,
      initialNote: note,
    );
    if (draft == null || !mounted) return;
    try {
      if (note != null) {
        await TrainerConsoleService.instance.updateClientNote(
          noteId: note.id,
          content: draft.content,
          category: draft.category,
          tags: draft.tags,
          isPinned: draft.isPinned,
        );
      } else {
        await TrainerConsoleService.instance.createClientNote(
          athleteId: widget.athleteId,
          content: draft.content,
          category: draft.category,
          tags: draft.tags,
          isPinned: draft.isPinned,
        );
      }
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ذخیره یادداشت: $e')),
      );
    }
  }

  Future<void> _showAddCheckInSheet() async {
    final draft = await ClientCheckInEditorSheet.show(
      context,
      initialWeight: _overview?.athlete.weight,
    );
    if (draft == null || !mounted) return;
    try {
      await TrainerConsoleService.instance.createCheckInForClient(
        athleteId: widget.athleteId,
        weightKg: draft.weightKg,
        sleepQuality: draft.sleepQuality,
        energyLevel: draft.energyLevel,
        sorenessLevel: draft.sorenessLevel,
        adherenceScore: draft.adherenceScore,
        notes: draft.notes,
      );
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ثبت چک‌این: $e')),
      );
    }
  }

  Future<void> _reviewCheckIn(TrainerCheckInModel ci) async {
    final withAthlete = ci.athlete != null
        ? ci
        : TrainerCheckInModel(
            id: ci.id,
            trainerId: ci.trainerId,
            athleteId: ci.athleteId,
            submittedBy: ci.submittedBy,
            status: ci.status,
            weightKg: ci.weightKg,
            sleepQuality: ci.sleepQuality,
            energyLevel: ci.energyLevel,
            sorenessLevel: ci.sorenessLevel,
            adherenceScore: ci.adherenceScore,
            notes: ci.notes,
            photos: ci.photos,
            trainerFeedback: ci.trainerFeedback,
            reviewedAt: ci.reviewedAt,
            createdAt: ci.createdAt,
            athlete: _overview?.athlete,
          );
    final res = await TrainerCheckInReviewSheet.show(
      context,
      checkIn: withAthlete,
    );
    if (res == null || !mounted) return;
    try {
      await TrainerConsoleService.instance.reviewCheckIn(
        checkInId: ci.id,
        feedback: res.feedback,
      );
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در ثبت بازخورد چک‌این: $e')),
      );
    }
  }

  Future<void> _togglePinNote(TrainerClientNoteModel note) async {
    try {
      await TrainerConsoleService.instance.updateClientNote(
        noteId: note.id,
        isPinned: !note.isPinned,
      );
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در تغییر سنجاق یادداشت: $e')),
      );
    }
  }

  Future<void> _confirmDeleteNote(TrainerClientNoteModel note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'حذف یادداشت',
          style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 15),
        ),
        content: const Text(
          'آیا از حذف این یادداشت خصوصی اطمینان دارید؟',
          style: TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('انصراف'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.errorColor),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await TrainerConsoleService.instance.deleteClientNote(note.id);
      if (!mounted) return;
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطا در حذف یادداشت: $e')),
      );
    }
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
                              ),
                              Client360ProgramsTab(
                                overview: overview,
                                onCreateWorkout: _openWorkoutBuilder,
                                onCreateMeal: _openMealBuilder,
                                onAssignTemplate: _assignFromTemplate,
                                onEditWorkout: (id) =>
                                    _openWorkoutBuilder(programId: id),
                                onEditMeal: (id) => _openMealBuilder(planId: id),
                                onAddCheckIn: _showAddCheckInSheet,
                                onReviewCheckIn: _reviewCheckIn,
                              ),
                              Client360NotesAndConfidentialTab(
                                overview: overview,
                                onAddNote: () => _showNoteEditorSheet(),
                                onEditNote: (note) =>
                                    _showNoteEditorSheet(note: note),
                                onTogglePin: _togglePinNote,
                                onDeleteNote: _confirmDeleteNote,
                              ),
                              Client360SubscriptionsTab(
                                overview: overview,
                                onOpenChat: _openChat,
                              ),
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
