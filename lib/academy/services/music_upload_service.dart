import 'dart:io';
import 'package:dio/dio.dart';
import 'package:gymaipro/core/local_media_upload.dart';
import 'package:gymaipro/services/simple_profile_service.dart';

class MusicUploadService {
  Future<String> uploadMusic(
    File audioFile, {
    void Function(double progress)? onProgress,
    String? uploadContext,
  }) async {
    if (uploadContext != 'private_chat' && !await canUploadMusic())
      throw Exception('دسترسی آپلود موزیک ندارید');
    return uploadLocalMedia(
      await MultipartFile.fromFile(audioFile.path),
      bucket: uploadContext == 'private_chat' ? 'chat' : 'general',
      onProgress: onProgress,
    );
  }

  Future<bool> canUploadMusic() async {
    final profile = await SimpleProfileService.queryCurrentUserProfile(
      select: 'role',
    );
    return ['admin', 'trainer'].contains(profile?['role']);
  }
}
