import 'package:flutter/foundation.dart';
import 'package:gymaipro/core/backend_client.dart';

/// URL helper for Flutter Web media and API resources.
///
/// Legacy Supabase `/functions/v1/music-proxy` rewriting was removed; media
/// hosts now serve direct CORS headers configured by `scripts/fix-music-cdn-cors.sh`.
abstract final class WebProxyUrl {
  static bool get enabled => kIsWeb;

  static bool needsProxy(String url) => false;

  static String resolve(String url) => url.trim();

  static Map<String, String> fetchHeaders() {
    final headers = <String, String>{};
    try {
      final token = GymBackend.instance.client.auth.currentSession?.accessToken;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {}
    return headers;
  }

  static Uri proxyUri(Uri original) => original;
}
