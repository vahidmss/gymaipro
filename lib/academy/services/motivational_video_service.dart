import 'package:flutter/foundation.dart';
import 'package:gymaipro/academy/models/motivational_video.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/utils/cache_service.dart';

class MotivationalVideoService {
  static const String _cacheKey = 'academy_motivational_videos';
  static const Duration _cacheExpiry = Duration(minutes: 30);

  static Future<List<MotivationalVideo>> fetchVideos({
    bool forceRefresh = false,
    int perPage = 100,
  }) async {
    if (!forceRefresh) {
      final lastUpdate = await CacheService.getUpdatedAt(_cacheKey);
      if (lastUpdate != null &&
          DateTime.now().difference(lastUpdate) < _cacheExpiry) {
        final cachedData = await CacheService.getJsonList(_cacheKey);
        if (cachedData != null) {
          return cachedData
              .cast<Map<String, dynamic>>()
              .map(MotivationalVideo.fromJson)
              .toList();
        }
      }
    }

    try {
      final pageSize = perPage.clamp(1, 100);
      final response = await ApiClient.instance.get<List<dynamic>>(
        '/content/motivational-videos',
        queryParameters: {'per_page': pageSize},
      );

      if (response.statusCode == 200 && response.data != null) {
        final videos = <MotivationalVideo>[];
        for (final item in response.data!) {
          if (item is! Map) continue;
          try {
            final video = MotivationalVideo.fromWordPressJson(
              Map<String, dynamic>.from(item),
            );
            if (video.videoUrl.isNotEmpty) {
              videos.add(video);
            }
          } catch (e) {
            if (kDebugMode) {
              debugPrint('VideoService: Error parsing video item: $e');
            }
          }
        }

        if (videos.isNotEmpty) {
          final jsonData = videos.map((v) => v.toJson()).toList();
          await CacheService.setJson(_cacheKey, jsonData);
        }
        return videos;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('VideoService: Error fetching from backend proxy: $e');
      }
      final cachedData = await CacheService.getJsonList(_cacheKey);
      if (cachedData != null) {
        return cachedData
            .cast<Map<String, dynamic>>()
            .map(MotivationalVideo.fromJson)
            .toList();
      }
    }

    return [];
  }

  static Future<MotivationalVideo?> fetchVideoById(int id) async {
    try {
      final videos = await fetchVideos();
      for (final video in videos) {
        if (video.id == id) return video;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> incrementViewCount(int id) async {
    // View counts are optional telemetry; no-op until a dedicated backend counter exists.
  }

  static Future<void> clearCache() async {
    await CacheService.clear(_cacheKey);
  }
}
