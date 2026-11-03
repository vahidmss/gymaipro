import 'package:shared_preferences/shared_preferences.dart';

class ArticleLikeService {
  static const String _kLikedArticlesKey = 'gym_ai_liked_articles_ids';

  static Future<({bool liked, int likeCount})> getState(int articleId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kLikedArticlesKey) ?? [];
      final liked = list.contains(articleId.toString());
      final count = prefs.getInt('article_like_count_$articleId') ?? (liked ? 1 : 0);
      return (liked: liked, likeCount: count);
    } catch (_) {
      return (liked: false, likeCount: 0);
    }
  }

  static Future<({bool liked, int likeCount})> toggle(int articleId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_kLikedArticlesKey) ?? [];
      final idStr = articleId.toString();
      bool nowLiked = false;
      int count = prefs.getInt('article_like_count_$articleId') ?? 0;

      if (list.contains(idStr)) {
        list.remove(idStr);
        nowLiked = false;
        count = count > 0 ? count - 1 : 0;
      } else {
        list.add(idStr);
        nowLiked = true;
        count += 1;
      }

      await prefs.setStringList(_kLikedArticlesKey, list);
      await prefs.setInt('article_like_count_$articleId', count);

      return (liked: nowLiked, likeCount: count);
    } catch (_) {
      return (liked: false, likeCount: 0);
    }
  }
}
