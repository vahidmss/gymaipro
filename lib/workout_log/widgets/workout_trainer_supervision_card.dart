import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/services/ai_trainer_service.dart';
import 'package:gymaipro/widgets/gymai_trainer_avatar.dart';
import 'package:gymaipro/workout_log/widgets/workout_log_colors.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/workout_log/services/beginner_starter_program_service.dart';

/// کارت خلوت مربی + انتخاب جلسه — بدون نقشه.
class WorkoutTrainerSupervisionCard extends StatefulWidget {
  const WorkoutTrainerSupervisionCard({
    required this.programId,
    required this.selectedProgram,
    required this.selectedSession,
    required this.onSessionSelected,
    super.key,
    this.sessionsLocked = false,
  });

  final String programId;
  final WorkoutProgram? selectedProgram;
  final WorkoutSession? selectedSession;
  final void Function(WorkoutSession?) onSessionSelected;
  final bool sessionsLocked;

  @override
  State<WorkoutTrainerSupervisionCard> createState() =>
      _WorkoutTrainerSupervisionCardState();
}

class _WorkoutTrainerSupervisionCardState
    extends State<WorkoutTrainerSupervisionCard> {
  Map<String, dynamic>? _trainerInfo;
  bool _isLoading = true;
  bool _isStarter = false;
  bool _isAi = false;
  bool _isPersonal = false;
  int _loadId = 0;

  @override
  void initState() {
    super.initState();
    _loadTrainerInfo();
  }

  @override
  void didUpdateWidget(WorkoutTrainerSupervisionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.programId != widget.programId) {
      setState(() {
        _trainerInfo = null;
        _isLoading = true;
        _isStarter = false;
        _isAi = false;
        _isPersonal = false;
      });
      _loadTrainerInfo();
    }
  }

  Future<void> _loadTrainerInfo() async {
    final loadId = ++_loadId;
    final programId = widget.programId;
    _isStarter =
        widget.selectedProgram?.generatedBy ==
        BeginnerStarterProgramService.generatedByKey;
    _isAi = _isStarter || widget.selectedProgram?.isSelfServiceAi == true;
    final client = GymBackend.instance.client;
    final owner = client.auth.currentUser?.id;
    bool current() =>
        mounted &&
        loadId == _loadId &&
        widget.programId == programId &&
        client.auth.currentUser?.id == owner;
    try {
      final row = await client
          .from('workout_programs')
          .select()
          .eq('id', programId)
          .maybeSingle();
      if (!current()) return;
      final data = row?['data'];
      final starter =
          widget.selectedProgram?.generatedBy ==
              BeginnerStarterProgramService.generatedByKey ||
          BeginnerStarterProgramService.isStarterProgramData(data);
      final ai =
          starter ||
          (widget.selectedProgram?.isSelfServiceAi == true ||
              data is Map && data['is_self_service_ai'] == true);
      final trainerId =
          row?['trainer_id']?.toString() ?? widget.selectedProgram?.trainerId;
      final personal =
          !starter &&
          !ai &&
          (trainerId == null ||
              trainerId.isEmpty ||
              trainerId == row?['user_id']);
      setState(() {
        _isStarter = starter;
        _isAi = ai;
        _isPersonal = personal;
        _isLoading = false;
      });
      if (personal) return;
      final profile = ai
          ? await AITrainerService.getAITrainerProfile()
          : trainerId == null
          ? null
          : await ProfileRepository.instance.fetchProfile(trainerId);
      if (current()) setState(() => _trainerInfo = profile);
    } catch (_) {
      if (current()) setState(() => _isLoading = false);
    }
  }

  String _getTrainerName() {
    if (_isAi || widget.selectedProgram?.isSelfServiceAi == true) {
      return AITrainerService.displayNameFromProfile(_trainerInfo);
    }
    if (_isPersonal) return 'برنامه شخصی شما';
    if (_trainerInfo == null)
      return _isLoading ? 'در حال دریافت اطلاعات برنامه…' : 'مربی برنامه';
    final first = _trainerInfo!['first_name'] as String? ?? '';
    final last = _trainerInfo!['last_name'] as String? ?? '';
    final username = _trainerInfo!['username'] as String? ?? '';
    final full = '$first $last'.trim();
    if (full.isNotEmpty) return full;
    if (username.isNotEmpty) return username;
    return 'مربی برنامه';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 4.h),
      padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 12.h),
      decoration: BoxDecoration(
        color: WorkoutLogColors.sectionBackground(context),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: WorkoutLogColors.inputBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GymaiTrainerAvatar(
                size: 36.w,
                avatarUrl: _trainerInfo?['avatar_url'] as String?,
                userId: _trainerInfo?['id'] as String?,
                username: _isAi
                    ? AITrainerService.systemUsername
                    : _trainerInfo?['username'] as String?,
                firstName: _trainerInfo?['first_name'] as String?,
                lastName: _trainerInfo?['last_name'] as String?,
                fallback: Icon(
                  LucideIcons.user,
                  color: WorkoutLogColors.iconOnSurface(context),
                  size: 18.sp,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isStarter
                          ? 'مربی هوشمند · برنامهٔ رایگان'
                          : _isAi
                          ? 'مربی هوشمند برنامه'
                          : _isPersonal
                          ? 'منبع برنامه'
                          : 'برنامه ارائه‌شده توسط',
                      style: WorkoutLogTypography.caption(
                        context,
                        color: WorkoutLogColors.mutedText(context),
                      ),
                    ),
                    Text(
                      _getTrainerName(),
                      style: WorkoutLogTypography.sectionTitle(context)
                          .copyWith(fontSize: 13.5.sp),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.selectedProgram != null) ...[
            if (widget.selectedProgram!.name.trim().isNotEmpty) ...[
              SizedBox(height: 8.h),
              Text(
                widget.selectedProgram!.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: WorkoutLogTypography.caption(context),
              ),
            ],
            SizedBox(height: 12.h),
            Text(
              widget.selectedSession == null
                  ? 'برای شروع، جلسه‌ات را انتخاب کن'
                  : 'جلسه انتخاب‌شده',
              style: WorkoutLogTypography.caption(
                context,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 8.h),
            SizedBox(
              height: 34.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: widget.selectedProgram!.sessions.length,
                separatorBuilder: (_, __) => SizedBox(width: 8.w),
                itemBuilder: (context, index) {
                  final session = widget.selectedProgram!.sessions[index];
                  final isSelected = widget.selectedSession?.day == session.day;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10.r),
                      onTap: widget.sessionsLocked
                          ? null
                          : () => widget.onSessionSelected(session),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: EdgeInsets.symmetric(
                          horizontal: 12.w,
                          vertical: 7.h,
                        ),
                        decoration: BoxDecoration(
                          color: WorkoutLogColors.chipFill(
                            context,
                            selected: isSelected,
                          ),
                          borderRadius: BorderRadius.circular(10.r),
                          border: Border.all(
                            color: WorkoutLogColors.chipBorder(
                              context,
                              selected: isSelected,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.sessionsLocked && isSelected)
                              Padding(
                                padding: EdgeInsets.only(left: 5.w),
                                child: SizedBox(
                                  width: 10.w,
                                  height: 10.w,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5.w,
                                    color: WorkoutLogColors.iconOnSurface(
                                      context,
                                    ),
                                  ),
                                ),
                              ),
                            Text(
                              session.day,
                              style: WorkoutLogTypography.chip(
                                context,
                                selected: isSelected,
                              ).copyWith(fontSize: 12.5.sp),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (widget.selectedSession?.notes != null &&
                widget.selectedSession!.notes!.trim().isNotEmpty) ...[
              SizedBox(height: 10.h),
              _DayNotesCollapsed(notes: widget.selectedSession!.notes!),
            ],
          ],
        ],
      ),
    );
  }
}

class _DayNotesCollapsed extends StatefulWidget {
  const _DayNotesCollapsed({required this.notes});

  final String notes;

  @override
  State<_DayNotesCollapsed> createState() => _DayNotesCollapsedState();
}

class _DayNotesCollapsedState extends State<_DayNotesCollapsed> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: WorkoutLogColors.noteBackground(context),
      borderRadius: BorderRadius.circular(8.r),
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(8.r),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                LucideIcons.messageCircle,
                color: WorkoutLogColors.noteText(context),
                size: 14.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  widget.notes,
                  style: WorkoutLogTypography.note(context)
                      .copyWith(fontSize: 12.sp),
                  maxLines: _expanded ? 12 : 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                _expanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                size: 14.sp,
                color: WorkoutLogColors.mutedText(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
