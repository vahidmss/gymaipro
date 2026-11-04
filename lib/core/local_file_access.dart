import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/api_client.dart';

/// Obtain a short-lived URL only for our own storage origin.
class LocalFileAccess {
  static Future<String> playbackUrl(String url) async {
    final uri = Uri.tryParse(url), api = Uri.parse(AppConfig.apiBaseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        uri.origin != api.origin ||
        !uri.path.startsWith('${api.path}/storage/'))
      return url;
    final parts = uri.path.substring('${api.path}/storage/'.length).split('/');
    final response = await ApiClient.instance.post<Map<String, dynamic>>(
      '/storage/sign',
      data: {
        'bucket': parts.first,
        'path': parts.skip(1).join('/'),
        'expires_in': 900,
      },
    );
    return api.resolve(response.data!['url'] as String).toString();
  }

  static Map<String, String> headers(String url) {
    final uri = Uri.tryParse(url), api = Uri.parse(AppConfig.apiBaseUrl);
    final token = ApiClient.instance.accessToken;
    if (uri == null ||
        !uri.hasAuthority ||
        uri.origin != api.origin ||
        !uri.path.startsWith('${api.path}/storage/') ||
        token == null)
      return {};
    return {'Authorization': 'Bearer $token'};
  }
}
