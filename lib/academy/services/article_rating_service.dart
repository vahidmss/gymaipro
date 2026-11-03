import 'package:shared_preferences/shared_preferences.dart';

class ArticleRatingService {
  static Future<({double avg, int count, int? my})> getStats(int articleId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final myRating = prefs.getInt('article_my_rating_$articleId');
      final avg = prefs.getDouble('article_avg_rating_$articleId') ?? (myRating?.toDouble() ?? 5.0);
      final count = prefs.getInt('article_rating_count_$articleId') ?? (myRating != null ? 1 : 0);
      return (avg: avg, count: count, my: myRating);
    } catch (_) {
      return (avg: 5.0, count: 0, my: null);
    }
  }

  static Future<({double avg, int count})> upsert(int articleId, int rating) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('article_my_rating_$articleId', rating);
      await prefs.setDouble('article_avg_rating_$articleId', rating.toDouble());
      await prefs.setInt('article_rating_count_$articleId', 1);
      return (avg: rating.toDouble(), count: 1);
    } catch (_) {
      return (avg: rating.toDouble(), count: 1);
    }
  }
}
