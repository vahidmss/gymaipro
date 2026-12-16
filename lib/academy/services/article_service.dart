import 'package:gymaipro/academy/models/article.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/utils/cache_service.dart';

class ArticleService {
  static const String _cacheKey = 'academy_articles';
  static const Duration _cacheExpiry = Duration(minutes: 15);

  static Future<List<Article>> fetchArticles({
    int page = 1,
    int perPage = 20,
    bool forceRefresh = false,
  }) async {
    // Check cache for first page only
    if (page == 1 && !forceRefresh) {
      final lastUpdate = await CacheService.getUpdatedAt(_cacheKey);
      if (lastUpdate != null &&
          DateTime.now().difference(lastUpdate) < _cacheExpiry) {
        final cachedData = await CacheService.getJsonList(_cacheKey);
        if (cachedData != null) {
          return cachedData
              .cast<Map<String, dynamic>>()
              .map(Article.fromJson)
              .toList();
        }
      }
    }

    final response = await ApiClient.instance.get<List<dynamic>>(
      '/content/articles',
      queryParameters: {'page': page, 'per_page': perPage},
    );

    if (response.statusCode == 200 && response.data != null) {
      final articles = Article.listFromWordPress(response.data!);

      // Cache first page
      if (page == 1) {
        final jsonData = articles.map((article) => article.toJson()).toList();
        await CacheService.setJson(_cacheKey, jsonData);
      }

      return articles;
    }
    throw Exception('Failed to load articles: ${response.statusCode}');
  }

  static Future<Article> fetchArticleById(int id) async {
    final response = await ApiClient.instance.get<Map<String, dynamic>>(
      '/content/articles/$id',
    );

    if (response.statusCode == 200 && response.data != null) {
      return Article.fromWordPressJson(response.data!);
    }
    throw Exception('Failed to load article $id: ${response.statusCode}');
  }

  // Clear cache manually
  static Future<void> clearCache() async {
    await CacheService.clear(_cacheKey);
  }
}
