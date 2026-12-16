import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/admin/console/admin_management_shell.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/admin/screens/admin_command_center_page.dart';
import 'package:gymaipro/admin/screens/admin_dashboard_screen.dart';

void main() {
  group('AdminLegacyRouteMapper compatibility', () {
    test('preserves payoutRequestsIndex and accessControlIndex deep-links', () {
      final payout = AdminLegacyRouteMapper.mapIndex(
        AdminDashboardScreen.payoutRequestsIndex,
      );
      expect(payout.section, AdminConsoleSection.finops);
      expect(payout.subTab, 1);

      final access = AdminLegacyRouteMapper.mapIndex(
        AdminDashboardScreen.accessControlIndex,
      );
      expect(access.section, AdminConsoleSection.system);
      expect(access.subTab, 1);

      final certs = AdminLegacyRouteMapper.mapIndex(13);
      expect(certs.section, AdminConsoleSection.approvals);
      expect(certs.subTab, 0);
    });
  });

  group('AdminCommandSummary model & Shell widget tests', () {
    test('parses AdminCommandSummary JSON accurately', () {
      final summary = AdminCommandSummary.fromJson(<String, dynamic>{
        'kpis': <String, dynamic>{
          'total_users': 420,
          'trainers_count': 35,
          'athletes_count': 380,
          'banned_users_count': 2,
          'new_users_7d': 18,
          'pending_payouts_count': 3,
          'pending_payouts_rial': 45000000,
          'pending_certificates_count': 2,
          'pending_custom_exercises_count': 4,
          'frozen_escrows_count': 1,
          'crashes_24h_count': 5,
          'open_crashes_total': 11,
          'monthly_revenue_rial': 120000000,
        },
        'badges': <String, dynamic>{
          'approvals': 6,
          'finops': 4,
          'system': 5,
        },
        'urgent_queue': const <Map<String, dynamic>>[],
        'recent_audits': const <Map<String, dynamic>>[],
        'system_health': <String, dynamic>{
          'database_ok': true,
          'database_latency_ms': 14,
          'uptime_seconds': 7200,
          'heap_used_mb': 95,
          'rss_mb': 160,
        },
      });

      expect(summary.kpis.totalPendingApprovals, 6);
      expect(summary.badges.total, 15);
      expect(summary.systemHealth.databaseLatencyMs, 14);
    });

    testWidgets('renders Niventa-style AdminManagementShell and Command Center on desktop', (tester) async {
      var section = AdminConsoleSection.overview;
      final summary = AdminCommandSummary.fromJson(<String, dynamic>{
        'kpis': <String, dynamic>{
          'total_users': 150,
          'trainers_count': 12,
          'pending_payouts_count': 2,
          'pending_certificates_count': 1,
          'pending_custom_exercises_count': 2,
          'crashes_24h_count': 0,
        },
        'badges': <String, dynamic>{
          'approvals': 3,
          'finops': 2,
          'system': 0,
        },
        'urgent_queue': const <Map<String, dynamic>>[],
        'recent_audits': const <Map<String, dynamic>>[],
        'system_health': <String, dynamic>{
          'database_ok': true,
          'database_latency_ms': 11,
        },
      });

      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) => AdminManagementShell(
                activeSection: section,
                badges: summary.badges,
                health: summary.systemHealth,
                onNavigate: (next, {subTab = 0}) => setState(() => section = next),
                body: AdminCommandCenterPage(
                  summary: summary,
                  onRefresh: () async {},
                  onNavigate: (next, {subTab = 0}) => setState(() => section = next),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('فرماندهی و نظارت'), findsOneWidget);
      expect(find.text('کاربران و ایمنی'), findsOneWidget);
      expect(find.text('مالی و قیمت‌گذاری'), findsOneWidget);
      expect(find.text('ارتباطات، ممیزی و سیستم'), findsOneWidget);
      expect(find.text('کل کاربران'), findsOneWidget);
      expect(find.text('صف تأیید محتوا'), findsOneWidget);
    });
  });
}
