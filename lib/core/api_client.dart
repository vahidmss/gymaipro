import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/socket_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  late Dio dio;
  Future<bool>? _pendingRefresh;
  Dio? _refreshClient;
  String? _token;
  VoidCallback? onSessionInvalidated;

  String? get accessToken => _token;

  void setToken(String? token) {
    _token = token;
    SocketService.instance.sessionChanged(token);
  }

  Future<void> ensureTokenLoaded() async {
    await getAccessToken();
  }

  Future<String?> getAccessToken() async {
    if (_token != null && _token!.isNotEmpty) return _token;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('access_token');
    return _token;
  }

  void init({String? baseUrl, @visibleForTesting Dio? refreshClient}) {
    _refreshClient = refreshClient;
    final url = baseUrl ?? AppConfig.apiBaseUrl;
    dio = Dio(
      BaseOptions(
        baseUrl: url,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    // Initial async token load
    SharedPreferences.getInstance().then((prefs) {
      _token = prefs.getString('access_token');
    });

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final prefs = await SharedPreferences.getInstance();
          final token = prefs.getString('access_token');
          _token = token;
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          if (kDebugMode) {
            debugPrint('🌐 [API Request] ${options.method} ${options.uri}');
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          if (kDebugMode) {
            debugPrint(
              '✅ [API Response ${response.statusCode}] ${response.requestOptions.uri}',
            );
          }
          return handler.next(response);
        },
        onError: (DioException error, handler) async {
          if (kDebugMode) {
            debugPrint(
              '❌ [API Error ${error.response?.statusCode}] ${error.requestOptions.uri}: ${error.message}',
            );
          }

          final request = error.requestOptions;
          if (error.response?.statusCode == 401 &&
              !request.path.startsWith('/auth/') &&
              request.extra['retried_after_refresh'] != true) {
            final failedToken = request.headers['Authorization'];
            final current = await getAccessToken();
            final rotated = current != null && failedToken != 'Bearer $current';
            if (rotated || await refreshAccessToken()) {
              request.extra['retried_after_refresh'] = true;
              request.headers['Authorization'] = 'Bearer $_token';
              try {
                return handler.resolve(await dio.fetch<dynamic>(request));
              } on DioException catch (retryError) {
                return handler.next(retryError);
              }
            }
          }

          return handler.next(error);
        },
      ),
    );
  }

  Future<bool> refreshAccessToken() {
    return _pendingRefresh ??= _refreshToken().whenComplete(
      () => _pendingRefresh = null,
    );
  }

  Future<bool> _refreshToken() async {
    final prefs = await SharedPreferences.getInstance();
    final refreshToken = prefs.getString('refresh_token');
    if (refreshToken == null || refreshToken.isEmpty) return false;
    final refreshDio =
        _refreshClient ??
        Dio(
          BaseOptions(
            baseUrl: dio.options.baseUrl,
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 15),
          ),
        );
    try {
      final response = await refreshDio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      // A response for a signed-out/replaced session must never restore it.
      if (prefs.getString('refresh_token') != refreshToken) return false;
      final access = response.data?['accessToken'] as String?;
      final refresh = response.data?['refreshToken'] as String?;
      if (access == null ||
          access.isEmpty ||
          refresh == null ||
          refresh.isEmpty)
        return false;
      await prefs.setString('access_token', access);
      await prefs.setString('refresh_token', refresh);
      setToken(access);
      return true;
    } on DioException catch (error) {
      if ([400, 401, 403].contains(error.response?.statusCode) &&
          prefs.getString('refresh_token') == refreshToken) {
        await prefs.remove('access_token');
        await prefs.remove('refresh_token');
        setToken(null);
        onSessionInvalidated?.call();
      }
      return false;
    } finally {
      if (_refreshClient == null) refreshDio.close();
    }
  }

  // HTTP Helper Methods
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.get<T>(path, queryParameters: queryParameters, options: options);
  }

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.post<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.put<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.patch<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    return dio.delete<T>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<String?> uploadFile(File file, {String category = 'general'}) async {
    final fileName = file.path.split(Platform.pathSeparator).last;
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(file.path, filename: fileName),
    });

    final res = await dio.post<Map<String, dynamic>>(
      '/storage/upload/$category',
      data: formData,
    );
    if (res.statusCode == 200 || res.statusCode == 201) {
      final url = res.data?['url'] as String?;
      return url == null
          ? null
          : Uri.parse(AppConfig.apiBaseUrl).resolve(url).toString();
    }
    return null;
  }
}
