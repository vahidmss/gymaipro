import 'package:flutter/foundation.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:http/http.dart' as http;

/// Checks if the app backend is reachable from current network.
class BackendReachabilityService {
  BackendReachabilityService._();

  static const Duration _defaultTimeout = Duration(seconds: 5);

  static Future<bool> isBackendReachable({
    Duration timeout = _defaultTimeout,
    http.Client? client,
  }) async {
    final endpoint = AppConfig.backendHealthCheckUrl.replaceFirst(
      RegExp(r':443(?=/|$)'),
      '',
    );
    if (endpoint.isEmpty) {
      if (kDebugMode) {
        debugPrint('Backend health check URL is empty');
      }
      return false;
    }

    final headers = <String, String>{'Accept': 'application/json'};
    try {
      final response =
          await (client == null
                  ? http.get(Uri.parse(endpoint), headers: headers)
                  : client.get(Uri.parse(endpoint), headers: headers))
              .timeout(timeout);
      return response.statusCode == 200;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Backend reachability check failed: $e');
      }
    }

    return false;
  }
}
