import 'package:dio/dio.dart';
import 'package:gymaipro/core/backend_client.dart';

/// Preserve useful server feedback without displaying traces or transport details.
abstract final class UserFacingError {
  static String message(
    Object error, {
    String fallback = 'درخواست انجام نشد؛ دوباره تلاش کنید',
  }) {
    if (error is DioException) {
      if ([
        DioExceptionType.connectionError,
        DioExceptionType.connectionTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.sendTimeout,
      ].contains(error.type)) {
        return 'ارتباط با سرور برقرار نشد؛ اتصال را بررسی و دوباره تلاش کنید';
      }
      if (error.response?.statusCode == 401)
        return 'نشست شما پایان یافته است؛ دوباره وارد حساب شوید';
      final data = error.response?.data;
      final value = data is Map
          ? data['message'] ??
                (data['error'] is Map ? data['error']['message'] : null)
          : null;
      final candidate = value is List ? value.join('، ') : value;
      if (_safe(candidate)) return (candidate as String).trim();
      if (error.response?.statusCode == 429)
        return 'درخواست‌ها زیاد شده‌اند؛ کمی صبر کنید و دوباره تلاش کنید';
      if (error.response?.statusCode == 403)
        return 'این عملیات برای حساب شما در دسترس نیست';
      return fallback;
    }
    if (error is BackendException && _safe(error.message))
      return error.message.trim();
    return fallback;
  }

  static bool _safe(Object? value) =>
      value is String &&
      value.length <= 220 &&
      RegExp(r'[\u0600-\u06ff]').hasMatch(value) &&
      !RegExp(
        r'exception|stack|bearer|password|token|https?://|\bSELECT\b',
        caseSensitive: false,
      ).hasMatch(value);
}
