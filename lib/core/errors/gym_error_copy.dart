import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

/// Maps transport, HTTP, and runtime exceptions to safe, respectful Persian copy
/// without ever exposing raw exception strings or stack traces to the user.
abstract final class GymErrorCopy {
  static const String defaultFallback =
      'مشکلی در انجام درخواست پیش آمد؛ لطفاً دوباره تلاش کنید.';
  static const String networkError =
      'ارتباط با اینترنت برقرار نیست؛ اتصال شبکه را بررسی و دوباره تلاش کنید.';
  static const String timeoutError =
      'پاسخ‌گویی سرور زمان‌بر شد؛ لطفاً چند لحظه بعد دوباره تلاش کنید.';
  static const String tlsError =
      'برقراری ارتباط امن با سرور ممکن نشد؛ لطفاً دوباره تلاش کنید.';
  static const String cancelledError = 'درخواست لغو شد.';
  static const String unauthorizedError =
      'نشست کاربری شما منقضی شده است؛ لطفاً دوباره وارد حساب شوید.';
  static const String forbiddenError =
      'دسترسی لازم برای انجام این عملیات را ندارید.';
  static const String notFoundError = 'مورد درخواستی پیدا نشد.';
  static const String validationError =
      'اطلاعات واردشده معتبر نیست؛ لطفاً ورودی‌ها را بررسی کنید.';
  static const String conflictError =
      'این عملیات با وضعیت فعلی تداخل دارد؛ لطفاً صفحه را به‌روزرسانی کنید.';
  static const String rateLimitError =
      'تعداد درخواست‌ها زیاد است؛ لطفاً چند لحظه صبر کنید و دوباره تلاش کنید.';
  static const String serverError =
      'سرور موقتاً در دسترس نیست؛ لطفاً کمی بعد دوباره تلاش کنید.';
  static const String formatError =
      'داده‌های دریافتی قابل پردازش نیست؛ لطفاً دوباره تلاش کنید.';

  /// Returns user-safe Persian copy for [error]. Never leaks `$error`.
  static String from(
    Object error, {
    String fallback = defaultFallback,
  }) {
    if (error is SocketException) return networkError;
    if (error is TimeoutException) return timeoutError;
    if (error is HandshakeException) return tlsError;
    if (error is HttpException) return serverError;
    if (error is FormatException) return formatError;

    if (error is DioException) {
      return _fromDio(error, fallback: fallback);
    }

    return fallback;
  }

  static String _fromDio(
    DioException error, {
    required String fallback,
  }) {
    switch (error.type) {
      case DioExceptionType.connectionError:
        return networkError;
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return timeoutError;
      case DioExceptionType.badCertificate:
        return tlsError;
      case DioExceptionType.cancel:
        return cancelledError;
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        break;
    }

    final inner = error.error;
    if (inner is SocketException) return networkError;
    if (inner is TimeoutException) return timeoutError;
    if (inner is HandshakeException) return tlsError;

    final statusCode = error.response?.statusCode;
    final serverMessage = _extractSafeServerMessage(error.response?.data);

    if (statusCode != null) {
      switch (statusCode) {
        case 400:
        case 422:
          return serverMessage ?? validationError;
        case 401:
          return unauthorizedError;
        case 403:
          return forbiddenError;
        case 404:
          return notFoundError;
        case 408:
          return timeoutError;
        case 409:
          return serverMessage ?? conflictError;
        case 429:
          return rateLimitError;
        default:
          if (statusCode >= 500) return serverError;
      }
    }

    if (serverMessage != null) return serverMessage;
    return fallback;
  }

  static String? _extractSafeServerMessage(Object? data) {
    if (data is! Map<Object?, Object?>) return null;
    Object? value = data['message'];
    if (value == null) {
      final nested = data['error'];
      if (nested is Map<Object?, Object?>) {
        value = nested['message'];
      }
    }
    final Object? candidate = value is List<Object?>
        ? value.whereType<String>().join('، ')
        : value;
    if (_isSafePersianMessage(candidate)) {
      return (candidate! as String).trim();
    }
    return null;
  }

  static bool _isSafePersianMessage(Object? value) {
    if (value is! String) return false;
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > 220) return false;
    if (!RegExp(r'[\u0600-\u06FF]').hasMatch(trimmed)) return false;
    if (RegExp(
      r'exception|stack|trace|bearer|password|token|https?://|\bselect\b|\bnull\b',
      caseSensitive: false,
    ).hasMatch(trimmed)) {
      return false;
    }
    return true;
  }
}
