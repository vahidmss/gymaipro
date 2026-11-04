import 'package:flutter/foundation.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/ranking/models/ranking_score_breakdown.dart';

class RankingScoreService {
  factory RankingScoreService() => _instance;
  RankingScoreService._internal();
  static final RankingScoreService _instance = RankingScoreService._internal();
  Future<int> calculateTotalScore(String userId) async =>
      (await getScoreBreakdown(userId))?.totalScore ?? 0;
  Future<RankingScoreBreakdown?> getScoreBreakdown(String userId) async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/gamification/score',
        queryParameters: {'user_id': userId},
      );
      final row = response.data!;
      return RankingScoreBreakdown(
        totalScore: (row['totalScore'] as num?)?.toInt() ?? 0,
        dailyActivitiesScore:
            (row['dailyActivitiesScore'] as num?)?.toInt() ?? 0,
        currentStreak: (row['currentStreak'] as num?)?.toInt() ?? 0,
        currentStreakScore: (row['currentStreakScore'] as num?)?.toInt() ?? 0,
        longestStreak: (row['longestStreak'] as num?)?.toInt() ?? 0,
        longestStreakScore: (row['longestStreakScore'] as num?)?.toInt() ?? 0,
        activeDays: (row['activeDays'] as num?)?.toInt() ?? 0,
        activeDaysScore: (row['activeDaysScore'] as num?)?.toInt() ?? 0,
        totalWorkouts: (row['totalWorkouts'] as num?)?.toInt() ?? 0,
        totalWorkoutsScore: (row['totalWorkoutsScore'] as num?)?.toInt() ?? 0,
        totalMeals: (row['totalMeals'] as num?)?.toInt() ?? 0,
        totalMealsScore: (row['totalMealsScore'] as num?)?.toInt() ?? 0,
        articlesReadCount: (row['articlesReadCount'] as num?)?.toInt() ?? 0,
        articlesReadScore: (row['articlesReadScore'] as num?)?.toInt() ?? 0,
        achievementBonusScore:
            (row['achievementBonusScore'] as num?)?.toInt() ?? 0,
      );
    } catch (e) {
      debugPrint('❌ Error getting score breakdown: $e');
      return null;
    }
  }

  Future<void> updateUserScore(String userId) async {
    await ApiClient.instance.post<dynamic>(
      '/gamification/rankings',
      data: {'user_id': userId},
    );
  }
}
