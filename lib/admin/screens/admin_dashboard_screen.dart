import 'dart:async';
import 'package:flutter/material.dart';
import 'package:gymaipro/admin/console/admin_management_shell.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/screens/admin_approvals_hub.dart';
import 'package:gymaipro/admin/screens/admin_audit_log_page.dart';
import 'package:gymaipro/admin/screens/admin_chat_safety_hub.dart';
import 'package:gymaipro/admin/screens/admin_command_center_page.dart';
import 'package:gymaipro/admin/screens/admin_comms_hub.dart';
import 'package:gymaipro/admin/screens/admin_finops_hub.dart';
import 'package:gymaipro/admin/screens/admin_pricing_promo_hub.dart';
import 'package:gymaipro/admin/screens/admin_system_ops_hub.dart';
import 'package:gymaipro/admin/screens/admin_users_hub.dart';
import 'package:gymaipro/admin/services/admin_console_service.dart';
import 'package:gymaipro/admin/services/admin_service.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_components.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Main Enterprise Admin Management Console powered by the Niventa-inspired
/// [AdminManagementShell] consolidating 22 legacy screens into 9 structured hubs.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    this.initialIndex = 0,
    this.tabRequestSeq = 0,
    super.key,
  });

  /// Preserved legacy indices for existing notification/route deep-links.
  static const int payoutRequestsIndex = 16;
  static const int accessControlIndex = 20;

  final int initialIndex;
  final int tabRequestSeq;

  static _AdminDashboardScreenState? _activeState;

  /// Returns `true` if Admin console handled hardware Back by returning from a
  /// sub-section to the Executive Command Center.
  static bool tryHandleBackPress() {
    final state = _activeState;
    if (state == null || !state.mounted || !state._isAdmin) return false;
    return state._handleBackToOverview();
  }

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final AdminService _adminService = AdminService();

  late AdminConsoleSection _section;
  late int _subTab;
  int _subTabRequestSeq = 0;
  bool _isAdmin = false;
  bool _isChecking = true;
  String? _authError;
  AdminCommandSummary? _summary;
  bool _loadingSummary = true;
  String? _summaryError;

  @override
  void initState() {
    super.initState();
    AdminDashboardScreen._activeState = this;
    final mapped = AdminLegacyRouteMapper.mapIndex(widget.initialIndex);
    _section = mapped.section;
    _subTab = mapped.subTab;
    unawaited(_checkAdminStatus());
  }

  @override
  void dispose() {
    if (AdminDashboardScreen._activeState == this) {
      AdminDashboardScreen._activeState = null;
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != oldWidget.initialIndex ||
        widget.tabRequestSeq != oldWidget.tabRequestSeq) {
      final mapped = AdminLegacyRouteMapper.mapIndex(widget.initialIndex);
      SafeSetState.call(this, () {
        _section = mapped.section;
        _subTab = mapped.subTab;
        _subTabRequestSeq++;
      });
    }
  }

  bool _handleBackToOverview() {
    if (_section != AdminConsoleSection.overview) {
      SafeSetState.call(this, () {
        _section = AdminConsoleSection.overview;
        _subTab = 0;
        _subTabRequestSeq++;
      });
      return true;
    }
    return false;
  }

  Future<void> _checkAdminStatus() async {
    SafeSetState.call(this, () {
      _isChecking = true;
      _authError = null;
    });
    try {
      final user = GymBackend.instance.client.auth.currentUser;
      if (user == null) {
        SafeSetState.call(this, () {
          _isAdmin = false;
          _isChecking = false;
        });
        return;
      }

      final isAdmin = await _adminService.verifyAdminAccess();
      SafeSetState.call(this, () {
        _isAdmin = isAdmin;
        _isChecking = false;
      });

      if (isAdmin) {
        await _loadSummary();
      }
    } catch (_) {
      SafeSetState.call(this, () {
        _isAdmin = false;
        _isChecking = false;
        _authError = 'خطا در بررسی دسترسی مدیر. اتصال اینترنت را بررسی کنید.';
      });
    }
  }

  Future<void> _loadSummary() async {
    SafeSetState.call(this, () {
      _loadingSummary = true;
      _summaryError = null;
    });
    try {
      final res = await AdminConsoleService.instance.getSummary();
      SafeSetState.call(this, () {
        _summary = res;
        _loadingSummary = false;
      });
    } catch (e) {
      SafeSetState.call(this, () {
        _summaryError = 'خطا در بارگذاری خلاصه فرماندهی ادمین';
        _loadingSummary = false;
      });
    }
  }

  void _navigate(AdminConsoleSection section, {int subTab = 0}) {
    SafeSetState.call(this, () {
      _section = section;
      _subTab = subTab;
      _subTabRequestSeq++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    if (_isChecking) {
      return Scaffold(
        backgroundColor: p.bg,
        body: const Center(
          child: CircularProgressIndicator(color: AppTheme.goldColor),
        ),
      );
    }

    if (_authError != null) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: TrainerEmptyPanel(
              icon: LucideIcons.wifiOff,
              title: 'خطا در ارتباط با سرور',
              subtitle: _authError!,
              actionLabel: 'تلاش مجدد',
              onAction: () => unawaited(_checkAdminStatus()),
            ),
          ),
        ),
      );
    }

    // Safe non-admin state (never calls Navigator.pop on a root bottom-nav tab!)
    if (!_isAdmin) {
      return Scaffold(
        backgroundColor: p.bg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: TrainerEmptyPanel(
              icon: LucideIcons.lock,
              title: 'دسترسی فقط برای مدیران سامانه مجاز است',
              subtitle:
                  'حساب کاربری شما مجوز ورود به کنسول مدیریت جیم‌آی را ندارد.',
              actionLabel: Navigator.of(context).canPop() ? 'بازگشت' : null,
              onAction: Navigator.of(context).canPop()
                  ? () => Navigator.of(context).pop()
                  : null,
            ),
          ),
        ),
      );
    }

    return AdminManagementShell(
      activeSection: _section,
      onNavigate: _navigate,
      badges: _summary?.badges,
      health: _summary?.systemHealth,
      body: _buildSectionBody(),
    );
  }

  Widget _buildSectionBody() {
    return switch (_section) {
      AdminConsoleSection.overview => AdminCommandCenterPage(
          summary: _summary,
          loading: _loadingSummary,
          errorMessage: _summaryError,
          onRefresh: _loadSummary,
          onNavigate: _navigate,
        ),
      AdminConsoleSection.approvals => AdminApprovalsHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
          onDataChanged: _loadSummary,
        ),
      AdminConsoleSection.users => AdminUsersHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
          onDataChanged: _loadSummary,
        ),
      AdminConsoleSection.chats => AdminChatSafetyHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
        ),
      AdminConsoleSection.finops => AdminFinOpsHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
          onDataChanged: _loadSummary,
        ),
      AdminConsoleSection.pricing => AdminPricingPromoHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
        ),
      AdminConsoleSection.comms => AdminCommsHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
        ),
      AdminConsoleSection.audit => const AdminAuditLogPage(),
      AdminConsoleSection.system => AdminSystemOpsHub(
          initialSubTab: _subTab,
          tabRequestSeq: _subTabRequestSeq,
          health: _summary?.systemHealth,
          kpis: _summary?.kpis,
          onRefreshSummary: _loadSummary,
        ),
    };
  }
}
