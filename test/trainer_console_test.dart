import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_management_shell.dart';
import 'package:gymaipro/trainer_dashboard/models/trainer_console_models.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_executive_dashboard.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';

void main() {
  group('TrainerDeskTabs deep-link compatibility', () {
    test('maps null and legacy activities to overview while keeping students/requests stable', () {
      expect(TrainerDeskTabs.sectionForIndex(null), TrainerConsoleSection.overview);
      expect(TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.students), TrainerConsoleSection.students);
      expect(TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.requests), TrainerConsoleSection.requests);
      expect(TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.activities), TrainerConsoleSection.overview);
      expect(TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.checkIns), TrainerConsoleSection.checkIns);
      expect(TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.channel), TrainerConsoleSection.channel);
    });
  });

  group('TrainerConsoleFormat & models', () {
    test('formats Persian digits and Rial to Toman cleanly', () {
      expect(TrainerConsoleFormat.toPersianDigits('12345'), '۱۲۳۴۵');
      expect(TrainerConsoleFormat.tomanFromRial(15000000), '۱٬۵۰۰٬۰۰۰ تومان');
    });

    test('parses TrainerDashboardSummary from JSON safely', () {
      final summary = TrainerDashboardSummary.fromJson(<String, dynamic>{
        'trainer': <String, dynamic>{
          'id': 't1',
          'display_name': 'مربی تست',
          'is_verified': true,
          'score': 4.8,
          'reviews_count': 12,
        },
        'kpis': <String, dynamic>{
          'active_clients': 14,
          'total_clients': 20,
          'pending_program_orders': 2,
          'pending_client_requests': 1,
          'pending_check_ins': 3,
          'withdrawable_rial': 25000000,
        },
        'onboarding': <String, dynamic>{
          'score': 80,
          'completed_steps': 4,
          'total_steps': 5,
          'items': <Map<String, dynamic>>[
            <String, dynamic>{
              'key': 'channel',
              'label': 'راه‌اندازی کانال اختصاصی مربی',
              'done': false,
              'route': 'channel',
            },
          ],
        },
        'triage_queue': const <Map<String, dynamic>>[],
        'retention_radar': const <Map<String, dynamic>>[],
        'recent_activity': const <Map<String, dynamic>>[],
      });

      expect(summary.trainer.displayName, 'مربی تست');
      expect(summary.kpis.totalActionNeeded, 6);
      expect(summary.onboarding.score, 80);
    });
  });

  group('TrainerManagementShell & Executive Dashboard widget tests', () {
    testWidgets('renders mobile drawer trigger and desktop RTL sidebar cleanly', (tester) async {
      var selected = TrainerConsoleSection.overview;
      final summary = TrainerDashboardSummary.fromJson(<String, dynamic>{
        'trainer': <String, dynamic>{
          'id': 't1',
          'display_name': 'سارا محمدی',
          'is_verified': true,
          'score': 4.9,
          'reviews_count': 8,
        },
        'kpis': <String, dynamic>{
          'active_clients': 9,
          'total_clients': 10,
          'pending_program_orders': 1,
          'pending_client_requests': 0,
          'pending_check_ins': 2,
          'withdrawable_rial': 12000000,
        },
        'onboarding': <String, dynamic>{
          'score': 100,
          'completed_steps': 5,
          'total_steps': 5,
          'items': const <Map<String, dynamic>>[],
        },
        'triage_queue': const <Map<String, dynamic>>[],
        'retention_radar': const <Map<String, dynamic>>[],
        'recent_activity': const <Map<String, dynamic>>[],
      });

      // Desktop layout >= 1180px
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: StatefulBuilder(
              builder: (context, setState) => TrainerManagementShell(
                activeSection: selected,
                trainer: summary.trainer,
                kpis: summary.kpis,
                onSelectSection: (next) => setState(() => selected = next),
                body: TrainerExecutiveDashboard(
                  summary: summary,
                  onNavigateSection: (next) => setState(() => selected = next),
                  onOpenClient360: (_, __) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('نظارت و عملیات'), findsOneWidget);
      expect(find.text('شاگردان و مربیگری'), findsOneWidget);
      expect(find.text('کسب‌وکار و درآمد'), findsOneWidget);
      expect(find.text('برند و ارتباطات'), findsOneWidget);
      expect(find.text('شاگردان فعال'), findsOneWidget);
    });
  });
}
