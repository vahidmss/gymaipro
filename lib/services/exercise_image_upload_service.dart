import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/config/app_config.dart';
class ExerciseImageUploadService {
  Future<String> uploadImage(XFile file, {void Function(double progress)? onProgress}) async {
    final data = FormData.fromMap({'file': MultipartFile.fromBytes(await file.readAsBytes(), filename: file.name)});
    final result = await ApiClient.instance.dio.post<Map<String, dynamic>>('/storage/upload/exercises', data: data,
      onSendProgress: (sent, total) { if (total > 0) onProgress?.call(sent / total); });
    return Uri.parse(AppConfig.apiBaseUrl).resolve(result.data!['url'] as String).toString();
  }
}
