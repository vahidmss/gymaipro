import 'package:dio/dio.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/config/app_config.dart';
import 'dart:async';
import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:gymaipro/core/backend_client.dart';

/// آپلود پیوست چت خصوصی روی dl.gymaipro.ir
/// مسیر: chat/{conversationId}/{images|voice|files}/
class ChatMediaUploadService {
  static const int maxVoiceBytes = 8 * 1024 * 1024;
  static const int maxImageBytes = 8 * 1024 * 1024;
  static const int maxFileBytes = 20 * 1024 * 1024;

  Future<String> uploadVoiceFile(
    File file, {
    String? conversationId,
    void Function(double progress)? onProgress,
  }) async {
    final size = await file.length();
    if (size > maxVoiceBytes) {
      throw Exception('حجم پیام صوتی بیش از ۸ مگابایت است');
    }
    return _upload(
      file: file,
      mediaKind: 'voice',
      conversationId: conversationId,
      onProgress: onProgress,
      fallbackName: 'voice.m4a',
    );
  }

  Future<String> uploadImage(
    XFile file, {
    String? conversationId,
    void Function(double progress)? onProgress,
  }) async {
    final local = File(file.path);
    final size = await local.length();
    if (size > maxImageBytes) {
      throw Exception('حجم تصویر بیش از ۸ مگابایت است');
    }
    final name = file.name.isNotEmpty ? file.name : file.path;
    return _upload(
      file: local,
      mediaKind: 'image',
      conversationId: conversationId,
      onProgress: onProgress,
      fallbackName: name,
    );
  }

  Future<String> uploadFile(
    File file, {
    String? conversationId,
    void Function(double progress)? onProgress,
  }) async {
    final size = await file.length();
    if (size > maxFileBytes) {
      throw Exception('حجم فایل بیش از ۲۰ مگابایت است');
    }
    final name = file.path.split(RegExp(r'[\\/]')).last;
    return _upload(
      file: file,
      mediaKind: 'file',
      conversationId: conversationId,
      onProgress: onProgress,
      fallbackName: name,
    );
  }

  /// Web / Safari: pickers yield bytes (often no usable filesystem path).
  Future<String> uploadBytes({
    required List<int> bytes,
    required String mediaKind,
    required String filename,
    String? conversationId,
    void Function(double progress)? onProgress,
  }) async {
    final size = bytes.length;
    if (mediaKind == 'voice' && size > maxVoiceBytes) {
      throw Exception('حجم پیام صوتی بیش از ۸ مگابایت است');
    }
    if (mediaKind == 'image' && size > maxImageBytes) {
      throw Exception('حجم تصویر بیش از ۸ مگابایت است');
    }
    if (mediaKind == 'file' && size > maxFileBytes) {
      throw Exception('حجم فایل بیش از ۲۰ مگابایت است');
    }

    Session? session = GymBackend.instance.client.auth.currentSession;
    if (session == null || session.accessToken.isEmpty) {
      try {
        final refreshed = await GymBackend.instance.client.auth.refreshSession();
        session = refreshed.session;
      } catch (_) {}
      if (session == null || session.accessToken.isEmpty) {
        throw Exception('لطفاً ابتدا وارد حساب کاربری شوید');
      }
    }

    final data = FormData.fromMap({'file': MultipartFile.fromBytes(bytes, filename: filename)});
    final response = await ApiClient.instance.dio.post<Map<String, dynamic>>('/storage/upload/chat', data: data,
      onSendProgress: (sent, total) { if (total > 0) onProgress?.call(sent / total); });
    return Uri.parse(AppConfig.apiBaseUrl).resolve(response.data!['url'] as String).toString();
  }

  Future<String> _upload({
    required File file,
    required String mediaKind,
    required String? conversationId,
    required String fallbackName,
    void Function(double progress)? onProgress,
  }) async {
    if (!await file.exists()) {
      throw Exception('فایل وجود ندارد');
    }

    Session? session = GymBackend.instance.client.auth.currentSession;
    if (session == null || session.accessToken.isEmpty) {
      try {
        final refreshed = await GymBackend.instance.client.auth.refreshSession();
        session = refreshed.session;
      } catch (_) {}
      if (session == null || session.accessToken.isEmpty) {
        throw Exception('لطفاً ابتدا وارد حساب کاربری شوید');
      }
    }

    final data = FormData.fromMap({'file': await MultipartFile.fromFile(file.path, filename: fallbackName)});
    final response = await ApiClient.instance.dio.post<Map<String, dynamic>>('/storage/upload/chat', data: data,
      onSendProgress: (sent, total) { if (total > 0) onProgress?.call(sent / total); });
    return Uri.parse(AppConfig.apiBaseUrl).resolve(response.data!['url'] as String).toString();
  }

}
