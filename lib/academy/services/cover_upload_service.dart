import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:gymaipro/core/local_media_upload.dart';

class CoverUploadService {
  Future<String> uploadCover(
    File file, {
    void Function(double progress)? onProgress,
    String? uploadContext,
    int maxFileSizeBytes = 5 * 1024 * 1024,
  }) async => uploadLocalMedia(
    await MultipartFile.fromFile(file.path),
    onProgress: onProgress,
    maxFileSizeBytes: maxFileSizeBytes,
  );
  Future<String> uploadCoverBytes(
    Uint8List bytes, {
    required String fileName,
    void Function(double progress)? onProgress,
    String? uploadContext,
    int maxFileSizeBytes = 5 * 1024 * 1024,
  }) async => uploadLocalMedia(
    MultipartFile.fromBytes(bytes, filename: fileName),
    onProgress: onProgress,
    maxFileSizeBytes: maxFileSizeBytes,
  );
}
