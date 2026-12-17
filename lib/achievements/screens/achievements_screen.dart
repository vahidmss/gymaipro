import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/achievements/models/achievement.dart';
import 'package:gymaipro/achievements/services/achievement_service.dart';
import 'package:gymaipro/achievements/widgets/achievement_card.dart';
import 'package:gymaipro/core/gamification_labels.dart';
import 'package:gymaipro/design_system/components/gym_progress_ring.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/ranking/screens/leaderboard_screen.dart';
import 'package:gymaipro/services/score_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen>
    with TickerProviderStateMixin {
  TabController? _tabController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(AchievementService.instance.syncInviteAchievementsFromProfile());
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  void _ensureTabController(int length) {
    if (_tabController == null || _tabController!.length != length) {
      _tabController?.dispose();
      _tabController = TabController(length: length, vsync: this);
    }
  }

  List<AchievementCategory> _categories(AchievementService service) {
    final grouped = service.achievementsByCategory;
    const order = [
      AchievementCategory.platform,
      AchievementCategory.workout,
      AchievementCategory.nutrition,
      AchievementCategory.social,
      AchievementCategory.progress,
    ];
    return order.where((c) => (grouped[c] ?? []).isNotEmpty).toList();
  }

  List<Achievement> _sorted(List<Achievement> list) {
    final copy = List<Achievement>.from(list);
    copy.sort((a, b) {
      if (a.isUnlocked != b.isUnlocked) return a.isUnlocked ? -1 : 1;
      return a.title.compareTo(b.title);
    });
    return copy;
  }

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
          centerTitle: true,
          leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(LucideIcons.arrowRight, size: 22, color: t.textPrimary),
          ),
          title: Text(
            GamificationLabels.achievements,
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          actions: [
            IconButton(
              tooltip: GamificationLabels.ranking,
              onPressed: () {
                Navigator.push<void>(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const LeaderboardScreen(),
                  ),
                );
              },
              icon: Icon(
                GamificationLabels.rankingIcon,
                size: 20,
                color: t.textSecondary,
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Consumer2<AchievementService, ScoreService>(
          builder: (context, service, scoreService, _) {
            final categories = _categories(service);
            if (categories.isEmpty) {
              return Center(
                child: Text(
                  'هنوز دستاوردی ثبت نشده است',
                  style: GymTypography.body.copyWith(color: t.textSecondary),
                ),
              );
            }

            _ensureTabController(categories.length);
            final tabController = _tabController!;
            final unlocked = service.unlockedAchievements.length;
            final total = service.achievements.length;
            final progress = total == 0 ? 0.0 : (unlocked / total).clamp(0.0, 1.0);
            final pct = (progress * 100).round();

            return Column(
              children: [
                _ProgressSummaryHeader(
                  unlocked: unlocked,
                  total: total,
                  points: service.totalUnlockedRewardPoints,
                  leagueScore: scoreService.rankingScore,
                  progress: progress,
                  percent: pct,
                ),
                _CategoryUnderlineTabs(
                  controller: tabController,
                  categories: categories,
                  service: service,
                ),
                Expanded(
                  child: TabBarView(
                    controller: tabController,
                    children: categories.map((category) {
                      final items = _sorted(
                        service.achievementsByCategory[category] ?? [],
                      );
                      return RefreshIndicator(
                        color: t.accent,
                        onRefresh: () async {
                          await service.refreshFromDatabase(force: true);
                          await scoreService.loadFromDatabase(force: true);
                        },
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = items[index];
                            return AchievementCard(
                              achievement: item,
                              onTap: () => _showDetail(context, item),
                            );
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _showDetail(BuildContext context, Achievement achievement) {
    final t = context.tokens;
    final unlocked = achievement.isUnlocked;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: t.border),
      ),
      builder: (ctx) {
        final st = ctx.tokens;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: st.border,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                achievement.title,
                textAlign: TextAlign.center,
                style: GymTypography.heading.copyWith(color: st.textPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                achievement.description,
                textAlign: TextAlign.center,
                style: GymTypography.body.copyWith(color: st.textSecondary),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    GamificationLabels.pointsIcon,
                    size: 16,
                    color: st.inkAccent,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    unlocked
                        ? '+${GymNumbers.integer(achievement.points)} امتیاز دریافت کردید'
                        : 'پاداش: +${GymNumbers.integer(achievement.points)} امتیاز',
                    style: GymTypography.metaStrong.tabular.copyWith(
                      color: st.inkAccent,
                    ),
                  ),
                ],
              ),
              if (!unlocked) ...[
                const SizedBox(height: 14),
                Text(
                  '${GymNumbers.integer(achievement.currentValue)} از ${GymNumbers.integer(achievement.targetValue)} ${achievement.unit}',
                  textAlign: TextAlign.center,
                  style: GymTypography.meta.tabular.copyWith(
                    color: st.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: achievement.progress,
                    minHeight: 6,
                    backgroundColor: st.neutralFill,
                    valueColor: AlwaysStoppedAnimation<Color>(st.accent),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ProgressSummaryHeader extends StatelessWidget {
  const _ProgressSummaryHeader({
    required this.unlocked,
    required this.total,
    required this.points,
    required this.leagueScore,
    required this.progress,
    required this.percent,
  });

  final int unlocked;
  final int total;
  final int points;
  final int leagueScore;
  final double progress;
  final int percent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const goldAccent = Color(0xFFF2B738);
    const goldInk = Color(0xFFF5C249);
    const heroWhite = Color(0xFFF5F4EF);
    const heroMuted = Color(0xFFC9C7BE);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Container(
        height: 128,
        decoration: BoxDecoration(
          color: const Color(0xFF0A0B0E),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: t.isDark
                ? const Color(0x4DF2B738)
                : const Color(0x59C79221),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: t.isDark ? 0.34 : 0.14),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'images/trophy_hero_v2.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.centerLeft,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: Color(0xFF0A0B0E)),
            ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [
                      Color(0xFA0A0B0E),
                      Color(0xEB0A0B0E),
                      Color(0x590A0B0E),
                      Color(0x140A0B0E),
                    ],
                    stops: [0.0, 0.46, 0.72, 1.0],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                textDirection: TextDirection.rtl,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'تالار افتخارات',
                          style: GymTypography.metaStrong.copyWith(
                            fontSize: 12,
                            color: goldInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${GymNumbers.integer(unlocked)} از ${GymNumbers.integer(total)} دستاورد باز شده',
                          style: GymTypography.heading.tabular.copyWith(
                            fontSize: 17,
                            color: heroWhite,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'امتیاز کل: ${GymNumbers.integer(leagueScore)} · دستاوردها: ${GymNumbers.integer(points)}',
                          style: GymTypography.meta.tabular.copyWith(
                            fontSize: 12,
                            color: heroMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  DecoratedBox(
                    decoration: const BoxDecoration(
                      color: Color(0xC208090B),
                      shape: BoxShape.circle,
                    ),
                    child: GymProgressRing(
                      value: progress,
                      size: 64,
                      strokeWidth: 6,
                      color: goldAccent,
                      trackColor: const Color(0x38FFFFFF),
                      labelColor: heroWhite,
                      label: GymNumbers.percent(percent),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryUnderlineTabs extends StatelessWidget {
  const _CategoryUnderlineTabs({
    required this.controller,
    required this.categories,
    required this.service,
  });

  final TabController controller;
  final List<AchievementCategory> categories;
  final AchievementService service;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.borderSubtle)),
      ),
      child: TabBar(
        controller: controller,
        isScrollable: categories.length > 3,
        tabAlignment: TabAlignment.start,
        indicatorColor: t.accent,
        indicatorWeight: 2,
        indicatorSize: TabBarIndicatorSize.label,
        labelColor: t.inkAccent,
        unselectedLabelColor: t.textSecondary,
        dividerColor: Colors.transparent,
        labelStyle: GymTypography.metaStrong.tabular,
        unselectedLabelStyle: GymTypography.meta.tabular,
        tabs: categories.map((category) {
          final list = service.achievementsByCategory[category] ?? [];
          final done = list.where((a) => a.isUnlocked).length;
          return Tab(
            height: 44,
            text: '${category.displayName} (${GymNumbers.ratio(done, list.length)})',
          );
        }).toList(),
      ),
    );
  }
}
