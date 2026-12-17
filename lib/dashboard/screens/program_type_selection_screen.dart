import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_ranking/screens/trainer_ranking_screen.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحه انتخاب نوع برنامه — ساختار تمیز ۳سایزی با هویت یکپارچه.
class ProgramTypeSelectionScreen extends StatelessWidget {
  const ProgramTypeSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          systemOverlayStyle: context.systemOverlayStyle,
          backgroundColor: t.bg,
          foregroundColor: t.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
            onPressed: () => WidgetSafetyUtils.safePop(context),
          ),
          title: Text(
            'درخواست برنامه',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          centerTitle: true,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: ReadingColumn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'نوع برنامه را انتخاب کنید',
                    style: GymTypography.heroDisplay.copyWith(
                      color: t.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'مسیر مناسب هدف خود را انتخاب کنید تا برنامه شخصی شما آماده شود.',
                    style: GymTypography.body.copyWith(color: t.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  _ProgramOptionCard(
                    icon: LucideIcons.dumbbell,
                    title: 'برنامه تمرینی هوشمند',
                    subtitle: 'طراحی با مربی هوشمند جیم‌ای‌آی',
                    description:
                        'برنامه تمرینی اختصاصی بر اساس هدف، سطح آمادگی و تجهیزات شما.',
                    isHighlighted: true,
                    onTap: () {
                      unawaited(WorkoutProgramRequestNavigation.open(context));
                    },
                  ),
                  const SizedBox(height: 14),
                  _ProgramOptionCard(
                    icon: LucideIcons.userCheck,
                    title: 'برنامه از مربی تخصصی',
                    subtitle: 'همراهی مستقیم با مربیان تأییدشده',
                    description:
                        'دریافت برنامه تمرینی و غذایی شخصی همراه با بررسی و پشتیبانی مربی.',
                    isHighlighted: false,
                    onTap: () {
                      Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (context) => const TrainerRankingScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: t.neutralFill,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: t.borderSubtle),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(LucideIcons.info, size: 18, color: t.inkAccent),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'برنامه تمرینی جیم‌ای‌آی با چند پرسش کوتاه ساخته می‌شود و پرداخت فقط هنگام تایید نهایی انجام می‌گیرد. برای دریافت برنامه از مربی، انتخاب و تهیه اشتراک مربی لازم است.',
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgramOptionCard extends StatelessWidget {
  const _ProgramOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.isHighlighted,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String description;
  final bool isHighlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isHighlighted ? t.accentBorder : t.border,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: isHighlighted ? t.accentSoft : t.neutralFill,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        icon,
                        color: isHighlighted ? t.inkAccent : t.textPrimary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: GymTypography.heading.copyWith(
                              color: t.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      LucideIcons.chevronLeft,
                      color: t.textSecondary,
                      size: 18,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 56),
                  child: Text(
                    description,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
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
