import 'package:dio/dio.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/api_client.dart';

Future<String> uploadLocalMedia(
  MultipartFile file, {
  String bucket = 'general',
  void Function(double)? onProgress,
  int maxFileSizeBytes = 25 * 1024 * 1024,
}) async {
  if (file.length > maxFileSizeBytes.clamp(1, 25 * 1024 * 1024))
    throw Exception('حداکثر حجم فایل ۲۵ مگابایت است');
  final response = await ApiClient.instance.dio.post<Map<String, dynamic>>(
    '/storage/upload/$bucket',
    data: FormData.fromMap({'file': file}),
    onSendProgress: (sent, total) {
      if (total > 0) onProgress?.call(sent / total);
    },
  );
  final url = response.data?['url'] as String?;
  if (url == null || url.isEmpty) throw Exception('آپلود فایل انجام نشد');
  return Uri.parse(AppConfig.apiBaseUrl).resolve(url).toString();
}
