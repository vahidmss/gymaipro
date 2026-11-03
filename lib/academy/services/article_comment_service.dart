import 'package:flutter/foundation.dart';

class ArticleCommentService {
  static final Map<int, List<Map<String, dynamic>>> _localComments = {};

  static Future<List<Map<String, dynamic>>> fetchComments(int articleId) async {
    return _localComments[articleId] ?? [];
  }

  static Future<void> addComment({
    required int articleId,
    required String authorName,
    required String content,
    String? parentId,
  }) async {
    final comment = {
      'id': DateTime.now().millisecondsSinceEpoch.toString(),
      'article_id': articleId,
      'author_name': authorName,
      'content': content,
      'parent_id': parentId,
      'created_at': DateTime.now().toIso8601String(),
    };
    _localComments.putIfAbsent(articleId, () => []);
    _localComments[articleId]!.add(comment);
    if (kDebugMode) debugPrint('Comment added: $comment');
  }
}
