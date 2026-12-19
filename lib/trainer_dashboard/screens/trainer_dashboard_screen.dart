import 'package:flutter/material.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/trainer_channel/screens/trainer_channel_manage_screen.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_management_shell.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_360_detail_screen.dart';
import 'package:gymaipro/trainer_dashboard/screens/client_management/client_management_screen.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_check_ins_page.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_content_tab.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_executive_dashboard.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_finance_tab.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_profile_tab.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_requests_tab.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_services_tab.dart';
import 'package:gymaipro/trainer_dashboard/services/trainer_console_service.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';
import 'package:gymaipro/trainer_ranking/screens/trainer_detail_screen.dart';
import 'package:gymaipro/utils/safe_set_state.dart';

/// Main Trainer Management Console powered by the Niventa-inspired
/// [TrainerManagementShell] and 9 grouped operational modules.
class TrainerDashboardScreen extends StatefulWidget {
  const TrainerDashboardScreen({
    super.key,
    this.initialTabIndex,
    this.tabRequestSeq = 0,
  });

  /// Nullable so normal entry lands on [TrainerConsoleSection.overview],
  /// while notification deep-links passing [TrainerDeskTabs.students] (0) or
  /// [TrainerDeskTabs.requests] (1) open their exact section.
  final int? initialTabIndex;
  final int tabRequestSeq;

  static _TrainerDashboardScreenState? _activeState;

  /// Returns true if a sub-section was active and reset back to overview.
  static bool tryHandleBackPress() {
    final s = _activeState;
    if (s == null || !s.mounted) return false;
    return s._handleBackToOverview();
  }

  @override
  State<TrainerDashboardScreen> createState() => _TrainerDashboardScreenState();
}

class _TrainerDashboardScreenState extends State<TrainerDashboardScreen> {
  late TrainerConsoleSection _section;
  late final Set<TrainerConsoleSection> _mountedSections;
  String? _studentsSegment;
  int _studentsSegmentNonce = 0;
  int _refreshEpoch = 0;
  TrainerDashboardSummary? _summary;
  bool _loadingSummary = true;
  String? _summaryError;

  @override
  void initState() {
    super.initState();
    TrainerDashboardScreen._activeState = this;
    _section = TrainerDeskTabs.sectionForIndex(widget.initialTabIndex);
    _mountedSections = <TrainerConsoleSection>{_section};
    _loadSummary();
  }

  @override
  void dispose() {
    if (identical(TrainerDashboardScreen._activeState, this)) {
      TrainerDashboardScreen._activeState = null;
    }
    super.dispose();
  }

  bool _handleBackToOverview() {
    if (_section != TrainerConsoleSection.overview) {
      SafeSetState.call(this, () {
        _section = TrainerConsoleSection.overview;
        _mountedSections.add(TrainerConsoleSection.overview);
      });
      return true;
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant TrainerDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      final target = TrainerDeskTabs.sectionForIndex(widget.initialTabIndex);
      SafeSetState.call(this, () {
        _section = target;
        _mountedSections.add(target);
      });
    }
  }

  Future<void> _onTabDataChanged() async {
    SafeSetState.call(this, () => _refreshEpoch++);
    await _loadSummary();
  }

  Future<void> _loadSummary() async {
    SafeSetState.call(this, () {
      _loadingSummary = true;
      _summaryError = null;
    });
    try {
      final data = await TrainerConsoleService.instance.getDashboardSummary();
      SafeSetState.call(this, () {
        _summary = data;
        _loadingSummary = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _summaryError = 'خطا در بارگذاری خلاصه داشبورد مربی';
        _loadingSummary = false;
      });
    }
  }

  void _selectSection(TrainerConsoleSection next) {
    if (_section == next) return;
    SafeSetState.call(this, () {
      _section = next;
      _mountedSections.add(next);
    });
  }

  void _openStudentsWithSegment(String segment) {
    SafeSetState.call(this, () {
      _studentsSegment = segment;
      _studentsSegmentNonce++;
      _section = TrainerConsoleSection.students;
      _mountedSections.add(TrainerConsoleSection.students);
    });
  }

  void _openClient360(String athleteId, String athleteName) {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => Client360DetailScreen(
              athleteId: athleteId,
              athleteName: athleteName,
            ),
          ),
        )
        .then((_) => _loadSummary());
  }

  Future<void> _previewPublicProfile() async {
    final profMap = await SimpleProfileService.getCurrentProfile();
    if (!mounted || profMap == null) return;
    final profile = UserProfile.fromJson(profMap);
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TrainerDetailScreen(trainer: profile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TrainerManagementShell(
      activeSection: _section,
      onSelectSection: _selectSection,
      trainer: _summary?.trainer,
      kpis: _summary?.kpis,
      onPreviewPublicProfile: _previewPublicProfile,
      body: _buildSectionBody(),
    );
  }

  Widget _buildSectionBody() {
    const sections = TrainerConsoleSection.values;
    final activeIndex = sections.indexOf(_section);
    return IndexedStack(
      index: activeIndex < 0 ? 0 : activeIndex,
      children: [
        for (final sec in sections)
          _mountedSections.contains(sec)
              ? _buildSingleSection(sec)
              : const SizedBox.shrink(),
      ],
    );
  }

  Widget _buildSingleSection(TrainerConsoleSection section) {
    return switch (section) {
      TrainerConsoleSection.overview => TrainerExecutiveDashboard(
          summary: _summary,
          loading: _loadingSummary,
          errorMessage: _summaryError,
          onRefresh: _loadSummary,
          onNavigateSection: _selectSection,
          onOpenStudentsWithSegment: _openStudentsWithSegment,
          onOpenClient360: _openClient360,
        ),
      TrainerConsoleSection.requests => TrainerRequestsTab(
          onOpenClient360: _openClient360,
          onDataChanged: _onTabDataChanged,
          refreshToken: _refreshEpoch,
        ),
      TrainerConsoleSection.checkIns => TrainerCheckInsPage(
          onOpenClient360: _openClient360,
          onDataChanged: _onTabDataChanged,
          refreshToken: _refreshEpoch,
        ),
      TrainerConsoleSection.students => ClientManagementScreen(
          initialSegment: _studentsSegment,
          segmentNonce: _studentsSegmentNonce + _refreshEpoch,
          onDataChanged: _onTabDataChanged,
        ),
      TrainerConsoleSection.content => const TrainerContentTab(),
      TrainerConsoleSection.services => TrainerServicesTab(
          onPreviewPublicProfile: _previewPublicProfile,
          onDataChanged: _loadSummary,
        ),
      TrainerConsoleSection.finance => TrainerFinanceTab(
          onDataChanged: _loadSummary,
        ),
      TrainerConsoleSection.channel => const TrainerChannelManageScreen(),
      TrainerConsoleSection.profile => TrainerProfileTab(
          onPreviewPublicProfile: _previewPublicProfile,
          onDataChanged: _loadSummary,
        ),
    };
  }
}
