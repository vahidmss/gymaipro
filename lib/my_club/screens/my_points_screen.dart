import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/achievements/models/achievement.dart';
import 'package:gymaipro/achievements/screens/achievements_screen.dart';
import 'package:gymaipro/achievements/services/achievement_service.dart';
import 'package:gymaipro/core/gamification_labels.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/ranking/models/league.dart';
import 'package:gymaipro/ranking/models/user_ranking.dart';
import 'package:gymaipro/ranking/screens/leaderboard_screen.dart';
import 'package:gymaipro/ranking/services/ranking_service.dart';
import 'package:gymaipro/services/models/point_history.dart';
import 'package:gymaipro/services/score_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// هاب امتیاز واحد: فعالیت + بونوس دستاورد → لیگ.
class MyPointsScreen extends StatefulWidget {
  const MyPointsScreen({super.key});

  @override
  State<MyPointsScreen> createState() => _MyPointsScreenState();
}

class _MyPointsScreenState extends State<MyPointsScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  UserRanking? _ranking;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshData();
    });
  }

  Future<void> _refreshData({bool force = false}) async {
    final achievementService =
        Provider.of<AchievementService>(context, listen: false);
    final scoreService = Provider.of<ScoreService>(context, listen: false);

    await Future.wait<void>([
      achievementService.refreshFromDatabase(force: force),
      scoreService.loadFromDatabase(force: force),
      RankingService().getCurrentUserRanking().then((r) {
        if (mounted) setState(() => _ranking = r);
      }),
    ]);
  }

  League get _league {
    final id = _ranking?.currentLeague ?? 'bronze';
    return League.all.firstWhere((l) => l.id == id, orElse: () => League.bronze);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          onRefresh: () => _refreshData(force: true),
          color: AppTheme.goldColor,
          child: Consumer2<ScoreService, AchievementService>(
            builder: (context, scoreService, achievementService, _) {
              if (scoreService.isLoading &&
                  scoreService.activityEntries.isEmpty &&
                  scoreService.rankingScore == 0) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.only(top: 80.h),
                    child: const CircularProgressIndicator(
                      color: AppTheme.goldColor,
                      strokeWidth: 3,
                    ),
                  ),
                );
              }

              if (scoreService.lastLoadError != null &&
                  scoreService.activityEntries.isEmpty &&
                  scoreService.rankingScore == 0) {
                return _errorState(context, scoreService);
              }

              final activityEntries = scoreService.sortedActivityEntries;
              final unlocked = List<Achievement>.from(
                achievementService.unlockedAchievements,
              )..sort(
                  (a, b) => (b.unlockedAt ?? DateTime(2000))
                      .compareTo(a.unlockedAt ?? DateTime(2000)),
                );

              return ListView(
                padding: EdgeInsets.all(16.w),
                children: [
                  _heroCard(
                    context,
                    isDark: isDark,
                    score: scoreService.rankingScore,
                    unlockedCount: achievementService.unlockedAchievements.length,
                    totalCount: achievementService.achievements.length,
                  ),
                  SizedBox(height: 16.h),
                  _sectionTitle(context, 'منابع امتیاز'),
                  SizedBox(height: 8.h),
                  if (activityEntries.isEmpty)
                    _emptyHint(
                      context,
                      'با ثبت تمرین و وعده غذایی امتیاز می‌گیری',
                    )
                  else
                    ...activityEntries.map(
                      (e) => _activityTile(context, isDark, e),
                    ),
                  SizedBox(height: 16.h),
                  Row(
                    children: [
                      Expanded(child: _sectionTitle(context, 'دستاوردهای بازشده')),
                      TextButton(
                        onPressed: () {
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const AchievementsScreen(),
                            ),
                          );
                        },
                        child: Text(
                          'همه',
                          style: GymTypography.metaStrong.copyWith(
                            color: context.tokens.inkAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  if (unlocked.isEmpty)
                    _emptyHint(
                      context,
                      'دستاورد باز کن تا امتیاز بیشتری بگیری',
                    )
                  else
                    ...unlocked.take(8).map(
                          (a) => _achievementTile(context, isDark, a),
                        ),
                  SizedBox(height: 24.h),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _heroCard(
    BuildContext context, {
    required bool isDark,
    required int score,
    required int unlockedCount,
    required int totalCount,
  }) {
    final t = context.tokens;
    final rank = _ranking?.globalRank;
    const goldInk = Color(0xFFF5C249);
    const heroWhite = Color(0xFFF5F4EF);
    const heroMuted = Color(0xFFC9C7BE);

    return Container(
      height: 176,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0B0E),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: t.isDark ? const Color(0x4DF2B738) : const Color(0x59C79221),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.36 : 0.14),
            blurRadius: 18,
            offset: const Offset(0, 8),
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
                    Color(0xE80A0B0E),
                    Color(0x4D0A0B0E),
                    Color(0x000A0B0E),
                  ],
                  stops: [0.0, 0.44, 0.68, 0.85],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Icon(
                      GamificationLabels.pointsIcon,
                      color: goldInk,
                      size: 17,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'امتیاز شما',
                      style: GymTypography.metaStrong.copyWith(color: goldInk),
                    ),
                    const Spacer(),
                    Material(
                      color: const Color(0x24F2B738),
                      borderRadius: BorderRadius.circular(10),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => const LeaderboardScreen(),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(0x52F2B738),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            textDirection: TextDirection.rtl,
                            children: [
                              Icon(
                                GamificationLabels.rankingIcon,
                                size: 14,
                                color: goldInk,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                GamificationLabels.ranking,
                                style: GymTypography.metaStrong.copyWith(
                                  fontSize: 12,
                                  color: goldInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: 0.64,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          GymNumbers.integer(score),
                          style: GymTypography.kpiHero.copyWith(
                            fontSize: 34,
                            height: 1.05,
                            color: heroWhite,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          [
                            'لیگ ${_league.nameFa}',
                            if (rank != null && rank > 0)
                              'رتبه ${GymNumbers.integer(rank)}',
                            '${GymNumbers.integer(unlockedCount)} از ${GymNumbers.integer(totalCount)} دستاورد',
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.meta
                              .copyWith(color: heroMuted)
                              .tabular,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    final t = context.tokens;
    return Text(
      title,
      style: GymTypography.bodyStrong.copyWith(color: t.textPrimary),
    );
  }

  Widget _emptyHint(BuildContext context, String text) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      child: Text(
        text,
        style: GymTypography.meta.copyWith(color: t.textSecondary),
      ),
    );
  }

  Widget _activityTile(BuildContext context, bool isDark, PointHistory entry) {
    final t = context.tokens;
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.accentBorder),
            ),
            child: Icon(LucideIcons.sparkles, size: 16, color: t.inkAccent),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.sourceTitle,
                  style: GymTypography.metaStrong.copyWith(
                    color: t.textPrimary,
                  ),
                ),
                if (entry.description != null)
                  Text(
                    entry.description!,
                    style: GymTypography.meta.copyWith(color: t.textSecondary),
                  ),
              ],
            ),
          ),
          Text(
            '+${GymNumbers.integer(entry.points)}',
            style: GymTypography.metaStrong
                .copyWith(color: t.inkAccent)
                .tabular,
          ),
        ],
      ),
    );
  }

  Widget _achievementTile(
    BuildContext context,
    bool isDark,
    Achievement achievement,
  ) {
    final t = context.tokens;
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: GymRadius.radiusSm,
        border: Border.all(color: t.borderSubtle),
      ),
      child: Row(
        textDirection: TextDirection.rtl,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: t.accentSoft,
              borderRadius: GymRadius.radiusSm,
              border: Border.all(color: t.accentBorder),
            ),
            child: Icon(LucideIcons.award, size: 16, color: t.inkAccent),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              achievement.title,
              style: GymTypography.metaStrong.copyWith(color: t.textPrimary),
            ),
          ),
          Text(
            '+${GymNumbers.integer(achievement.points)} ${GamificationLabels.points}',
            style: GymTypography.metaStrong
                .copyWith(color: t.inkAccent)
                .tabular,
          ),
        ],
      ),
    );
  }

  Widget _errorState(BuildContext context, ScoreService scoreService) {
    final t = context.tokens;
    return ListView(
      padding: EdgeInsets.all(24.w),
      children: [
        SizedBox(height: 80.h),
        Icon(LucideIcons.wifiOff, size: 36, color: t.textSecondary),
        SizedBox(height: 12.h),
        Text(
          scoreService.lastLoadError ?? 'خطا در بارگذاری',
          textAlign: TextAlign.center,
          style: GymTypography.body.copyWith(color: t.textSecondary),
        ),
        SizedBox(height: 16.h),
        Center(
          child: TextButton(
            onPressed: () => _refreshData(force: true),
            child: Text(
              'تلاش مجدد',
              style: GymTypography.metaStrong.copyWith(color: t.inkAccent),
            ),
          ),
        ),
      ],
    );
  }
}
