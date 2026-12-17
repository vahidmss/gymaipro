import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/core/gamification_labels.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/ranking/models/league.dart';
import 'package:gymaipro/ranking/models/user_ranking.dart';
import 'package:gymaipro/ranking/screens/leaderboard_screen.dart';
import 'package:gymaipro/ranking/services/ranking_service.dart';
import 'package:gymaipro/services/score_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

/// متای فشرده امتیاز، لیگ و رتبه روی داشبورد (۱۳px جدولی).
class DashboardRankChip extends StatefulWidget {
  const DashboardRankChip({super.key});

  @override
  State<DashboardRankChip> createState() => _DashboardRankChipState();
}

class _DashboardRankChipState extends State<DashboardRankChip> {
  UserRanking? _ranking;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_load());
    });
  }

  Future<void> _load() async {
    try {
      final ranking = await RankingService().getCurrentUserRanking();
      if (!mounted) return;
      setState(() {
        _ranking = ranking;
        _loaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loaded = true);
    }
  }

  void _openLeaderboard() {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(builder: (_) => const LeaderboardScreen()),
    );
  }

  League _leagueById(String id) {
    return League.all.firstWhere(
      (l) => l.id == id,
      orElse: () => League.bronze,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final scoreService = context.watch<ScoreService>();
    final score = scoreService.rankingScore > 0
        ? scoreService.rankingScore
        : (_ranking?.totalScore ?? 0);
    final league = _leagueById(_ranking?.currentLeague ?? 'bronze');
    final rank = _ranking?.globalRank;

    if (!_loaded && score <= 0) {
      return const SizedBox.shrink();
    }

    final label = rank != null && rank > 0
        ? 'رتبه ${GymNumbers.integer(rank)} ${league.nameFa} · ${GymNumbers.integer(score)} ${GamificationLabels.points}'
        : 'لیگ ${league.nameFa} · ${GymNumbers.integer(score)} ${GamificationLabels.points}';

    return GestureDetector(
      onTap: _openLeaderboard,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          Icon(GamificationLabels.rankingIcon, size: 15, color: t.inkAccent),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              style: GymTypography.meta.tabular.copyWith(color: t.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
            ),
          ),
          const SizedBox(width: 2),
          Icon(LucideIcons.chevronLeft, size: 14, color: t.textTertiary),
        ],
      ),
    );
  }
}
