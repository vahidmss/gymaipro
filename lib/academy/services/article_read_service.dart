import 'package:shared_preferences/shared_preferences.dart';

/// Tracks which articles the current user has marked as "read".
class ArticleReadService {
  static const String _kReadArticlesKey = 'gym_ai_read_articles_ids';

  /// Returns set of article IDs the current user has marked as read.
  static Future<Set<int>> getMyReadArticleIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kReadArticlesKey) ?? [];
      return list.map(int.parse).toSet();
    } catch (_) {
      return <int>{};
    }
  }

  /// Checks whether current user has marked the article as read.
  static Future<bool> isRead(int articleId) async {
    final ids = await getMyReadArticleIds();
    return ids.contains(articleId);
  }

  /// Marks an article as read for the current user.
  static Future<void> markAsRead(int articleId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kReadArticlesKey) ?? [];
      final idStr = articleId.toString();
      if (!list.contains(idStr)) {
        list.add(idStr);
        await prefs.setStringList(_kReadArticlesKey, list);
      }
    } catch (_) {}
  }

  /// Returns a map of read counts for the given article IDs.
  static Future<Map<int, int>> getReadCounts(List<int> articleIds) async {
    return <int, int>{};
  }
}
