import 'package:gymaipro/academy/models/fitness_legend.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/utils/cache_service.dart';

class FitnessLegendService {
  static const String _cacheKey = 'academy_fitness_legends';
  static const Duration _cacheExpiry = Duration(minutes: 15);

  static Future<List<FitnessLegend>> fetchLegends({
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
              .map(FitnessLegend.fromJson)
              .toList();
        }
      }
    }

    final response = await ApiClient.instance.get<List<dynamic>>(
      '/content/fitness-legends',
      queryParameters: {'page': page, 'per_page': perPage},
    );

    if (response.statusCode == 200 && response.data != null) {
      final legends = FitnessLegend.listFromWordPress(response.data!);

      // Cache first page
      if (page == 1) {
        final jsonData = legends.map((legend) => legend.toJson()).toList();
        await CacheService.setJson(_cacheKey, jsonData);
      }

      return legends;
    }
    throw Exception('Failed to load legends: ${response.statusCode}');
  }

  static Future<FitnessLegend> fetchLegendById(int id) async {
    final response = await ApiClient.instance.get<Map<String, dynamic>>(
      '/content/fitness-legends/$id',
    );

    if (response.statusCode == 200 && response.data != null) {
      return FitnessLegend.fromWordPressJson(response.data!);
    }
    throw Exception('Failed to load legend $id: ${response.statusCode}');
  }

  // Clear cache manually
  static Future<void> clearCache() async {
    await CacheService.clear(_cacheKey);
  }
}
