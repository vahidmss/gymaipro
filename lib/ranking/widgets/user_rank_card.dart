import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/core/gamification_labels.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/ranking/models/user_ranking.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// کارت قهرمانی وضعیت رقابتی کاربر روی استیج کربن آهنی و طلای قهرمانی.
class UserRankCard extends StatelessWidget {
  const UserRankCard({
    required this.ranking,
    required this.displayRank,
    this.gapHint,
    this.compact = false,
    super.key,
  });

  final UserRanking ranking;
  final int displayRank;
  final String? gapHint;

  /// وقتی خودت داخل لیست هستی، تکرار رتبه کمتر شود
  final bool compact;

  static const _goldAccent = Color(0xFFF2B738);
  static const _goldInk = Color(0xFFF5C249);
  static const _heroWhite = Color(0xFFF5F4EF);
  static const _heroMuted = Color(0xFFC9C7BE);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final league = ranking.league;
    final next = league.nextLeague;
    final progress = league.getProgressToNextLeague(ranking.totalScore);
    final remaining = next == null
        ? 0
        : (next.minScore - ranking.totalScore).clamp(0, 999999);

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 6.h, 16.w, 12.h),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0B0E),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: t.isDark ? const Color(0x4DF2B738) : const Color(0x59C79221),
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
        children: [
          Positioned.fill(
            child: Image.asset(
              'images/trophy_hero_v2.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.centerLeft,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: Color(0xFF0A0B0E)),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerRight,
                    end: Alignment.centerLeft,
                    colors: [
                      Color(0xFC0A0B0E),
                      Color(0xEB0A0B0E),
                      Color(0xA60A0B0E),
                      Color(0x660A0B0E),
                    ],
                    stops: [0.0, 0.45, 0.74, 1.0],
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x000A0B0E),
                      Color(0xBA0A0B0E),
                    ],
                    stops: [0.45, 1.0],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!compact)
                  Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: const Color(0x26F2B738),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0x52F2B738)),
                        ),
                        child: const Icon(
                          LucideIcons.trophy,
                          size: 17,
                          color: _goldInk,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'رتبه ${GymNumbers.integer(displayRank)} · لیگ ${league.nameFa}',
                              style: GymTypography.bodyStrong.tabular.copyWith(
                                color: _heroWhite,
                              ),
                              textDirection: TextDirection.rtl,
                            ),
                            if (gapHint != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                gapHint!,
                                style: GymTypography.meta.copyWith(
                                  fontSize: 12,
                                  color: _goldInk,
                                ),
                                textDirection: TextDirection.rtl,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC08090B),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0x47F2B738)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Text(
                              GymNumbers.integer(ranking.totalScore),
                              style: GymTypography.heading.tabular.copyWith(
                                fontSize: 19,
                                height: 1.05,
                                color: _goldInk,
                              ),
                            ),
                            Text(
                              GamificationLabels.points,
                              style: GymTypography.consoleDense.copyWith(
                                fontSize: 10.5,
                                color: _heroMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      const Icon(
                        LucideIcons.flame,
                        size: 17,
                        color: _goldInk,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          gapHint ?? 'وضعیت شما در لیگ ${league.nameFa}',
                          style: GymTypography.bodyStrong.copyWith(
                            fontSize: 13.5,
                            color: _heroWhite,
                          ),
                          textDirection: TextDirection.rtl,
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                if (next != null) ...[
                  SizedBox(height: compact ? 12.h : 14.h),
                  Row(
                    textDirection: TextDirection.rtl,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        league.nameFa,
                        style: GymTypography.consoleDenseStrong.copyWith(
                          color: _goldInk,
                        ),
                      ),
                      Text(
                        remaining == 0
                            ? 'آماده صعود به ${next.nameFa}'
                            : '${GymNumbers.integer(remaining)} امتیاز تا ${next.nameFa}',
                        style: GymTypography.consoleDense.tabular.copyWith(
                          color: _heroMuted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress.clamp(0.0, 1.0),
                      minHeight: 5.5,
                      backgroundColor: const Color(0x2EFFFFFF),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        _goldAccent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
