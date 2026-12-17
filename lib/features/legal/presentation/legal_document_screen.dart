import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/layout/page_padding.dart';
import 'package:gymaipro/design_system/layout/page_scaffold.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';

/// Scrollable legal/about document screen capped to <= 65ch prose measure.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    required this.title,
    required this.body,
    super.key,
  });

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return GymPageScaffold(
      title: title,
      centerContent: true,
      body: GymPagePadding(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 32),
          child: ReadingColumn(
            child: Text(
              body,
              style: GymTypography.body.copyWith(
                height: 1.8,
                color: t.textPrimary,
              ),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
            ),
          ),
        ),
      ),
    );
  }
}

/// Returns Flutter's built-in LicensePage directly (fixes double Scaffold/AppBar).
class OpenSourceLicensesScreen extends StatelessWidget {
  const OpenSourceLicensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const LicensePage(
      applicationName: 'GymAI Pro',
      applicationVersion: '1.0.0',
      applicationLegalese: '© GymAI Pro',
    );
  }
}
