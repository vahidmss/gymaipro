import 'dart:io';
import 'package:dio/dio.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
class CoachVideoUploadService {
  Future<String> uploadVideo(File file, {void Function(double progress)? onProgress, String? uploadContext}) async {
    final data = FormData.fromMap({'file': await MultipartFile.fromFile(file.path)});
    final result = await ApiClient.instance.dio.post<Map<String, dynamic>>('/storage/upload/exercises', data: data,
      onSendProgress: (sent, total) { if (total > 0) onProgress?.call(sent / total); });
    return Uri.parse(AppConfig.apiBaseUrl).resolve(result.data!['url'] as String).toString();
  }
  Future<bool> canUploadVideo() async {
    final profile = await SimpleProfileService.queryCurrentUserProfile(select: 'role');
    return ['admin', 'trainer'].contains(profile?['role']);
  }
}
