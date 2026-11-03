import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/socket_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ============================================================================
/// PURE CLIENT-SIDE REST API BRIDGE (FLUTTER FRONTEND)
/// ============================================================================
/// This file is purely a client-side HTTP caller.
/// It does NOT contain any backend, database, SQL, or server logic.
/// All backend business logic and PostgreSQL queries reside 100% in NestJS (`backend/`).
/// Every method here makes standard HTTP REST calls (GET/POST/PUT/DELETE)
/// or Socket.IO events to the NestJS server.
/// ============================================================================

class GymBackend {
  static final GymBackend instance = GymBackend._();
  GymBackend._();

  final BackendClient client = BackendClient.instance;

  static Future<void> initialize({
    String? url,
    String? anonKey,
    dynamic authFlowType,
    dynamic postgrestOptions,
  }) async {
    ApiClient.instance.init();
    try {
      unawaited(SocketService.instance.connect());
    } catch (_) {}
  }
}

/// Client-side HTTP API Gateway connecting UI widgets to NestJS REST controllers.
class BackendClient {
  static final BackendClient instance = BackendClient._();
  BackendClient._();

  final BackendAuth auth = BackendAuth.instance;
  final BackendStorage storage = BackendStorage.instance;
  final BackendFunctions functions = BackendFunctions.instance;

  BackendQueryBuilder from(String table) => BackendQueryBuilder(table);

  BackendRealtimeChannel channel(String topic, [dynamic opts]) =>
      BackendRealtimeChannel(topic);

  Future<T> rpc<T>(String fn, {Map<String, dynamic>? params}) async {
    try {
      final res = await ApiClient.instance.post<dynamic>(
        '/rpc/$fn',
        data: params,
      );
      final dynamic data = res.data;
      if (data is T) return data;
      if (T == int) return (int.tryParse(data.toString()) ?? 0) as T;
      if (T == bool) return (data == true || data.toString() == 'true') as T;
      if (T == String) return (data?.toString() ?? '') as T;
      return data as T;
    } catch (e) {
      if (kDebugMode) debugPrint('API RPC error for $fn: $e');
      if (T == int) return 0 as T;
      if (T == bool) return false as T;
      if (T == List) return [] as T;
      if (T == Map) return {} as T;
      return null as T;
    }
  }
}

/// Client-side session and JWT manager
class BackendAuth {
  static final BackendAuth instance = BackendAuth._();
  BackendAuth._();

  final StreamController<BackendAuthState> _authStateController =
      StreamController<BackendAuthState>.broadcast();

  Stream<BackendAuthState> get onAuthStateChange => _authStateController.stream;

  void stopAutoRefresh() {}
  void startAutoRefresh() {}

  Future<BackendSessionResponse> refreshSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString('refresh_token');
      if (refreshToken != null && refreshToken.isNotEmpty) {
        final res = await ApiClient.instance.post<Map<String, dynamic>>(
          '/auth/refresh',
          data: {'refreshToken': refreshToken},
        );
        if (res.statusCode == 200 || res.statusCode == 201) {
          final data = res.data ?? {};
          final newAccessToken = data['accessToken']?.toString();
          final newRefreshToken = data['refreshToken']?.toString();
          if (newAccessToken != null) {
            await prefs.setString('access_token', newAccessToken);
            ApiClient.instance.setToken(newAccessToken);
          }
          if (newRefreshToken != null) {
            await prefs.setString('refresh_token', newRefreshToken);
          }
          final session = currentSession;
          if (session != null) {
            _authStateController.add(
              BackendAuthState(BackendAuthEvent.tokenRefreshed, session),
            );
            return BackendSessionResponse(session: session, user: session.user);
          }
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('refreshSession error: $e');
    }
    final s = currentSession;
    return BackendSessionResponse(session: s, user: s?.user);
  }

  Future<BackendSessionResponse> signInWithPassword({
    String? email,
    String? phone,
    required String password,
  }) async {
    try {
      final res = await ApiClient.instance.post<Map<String, dynamic>>(
        '/auth/verify-otp',
        data: {'phone': phone ?? email ?? '', 'code': password},
      );
      final data = res.data ?? {};
      final accessToken = data['accessToken']?.toString() ?? '';
      final refreshToken = data['refreshToken']?.toString();
      if (accessToken.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('access_token', accessToken);
        ApiClient.instance.setToken(accessToken);
        if (refreshToken != null) {
          await prefs.setString('refresh_token', refreshToken);
        }
        final session = currentSession;
        if (session != null) {
          _authStateController.add(
            BackendAuthState(BackendAuthEvent.signedIn, session),
          );
          return BackendSessionResponse(session: session, user: session.user);
        }
      }
      throw BackendException('ورود با نام کاربری یا رمز عبور ناموفق بود');
    } catch (e) {
      throw BackendException(e.toString());
    }
  }

  BackendUser? get currentUser {
    final token = ApiClient.instance.accessToken;
    if (token == null || token.isEmpty) return null;

    try {
      final parts = token.split('.');
      if (parts.length == 3) {
        final normalized = base64Url.normalize(parts[1]);
        final payloadString = utf8.decode(base64Url.decode(normalized));
        final payloadMap = jsonDecode(payloadString);
        final Map<String, dynamic> payload = payloadMap is Map
            ? Map<String, dynamic>.from(payloadMap)
            : <String, dynamic>{};
        final sub = payload['sub']?.toString() ?? '';
        final phone = payload['phone']?.toString() ?? '';
        final role = payload['role']?.toString() ?? 'ATHLETE';

        return BackendUser(
          id: sub,
          phone: phone,
          email: payload['email']?.toString(),
          role: role,
          userMetadata: {
            'username': payload['username'] ?? '',
            'role': role,
            'phone': phone,
          },
        );
      }
    } catch (_) {}

    return BackendUser(
      id: 'default_user',
      phone: '',
      role: 'ATHLETE',
      userMetadata: {},
    );
  }

  BackendSession? get currentSession {
    final token = ApiClient.instance.accessToken;
    if (token == null || token.isEmpty) return null;
    final user = currentUser;
    if (user == null) return null;
    return BackendSession(accessToken: token, user: user);
  }

  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('access_token');
    await prefs.remove('refresh_token');
    await prefs.remove('register_token');
    ApiClient.instance.setToken(null);
    ApiClient.instance.init();
    SocketService.instance.disconnect();
    _authStateController.add(
      BackendAuthState(BackendAuthEvent.signedOut, null),
    );
  }
}

enum BackendAuthEvent { signedIn, signedOut, tokenRefreshed, userUpdated }

class BackendAuthState {
  final BackendAuthEvent event;
  final BackendSession? session;
  BackendAuthState(this.event, this.session);
}

class BackendSessionResponse {
  final BackendSession? session;
  final BackendUser? user;
  BackendSessionResponse({this.session, this.user});
}

class BackendUser {
  final String id;
  final String? email;
  final String? phone;
  final String role;
  final Map<String, dynamic> userMetadata;
  final Map<String, dynamic> appMetadata;
  final String? createdAt;

  BackendUser({
    required this.id,
    this.email,
    this.phone,
    this.role = 'ATHLETE',
    this.userMetadata = const {},
    this.appMetadata = const {},
    this.createdAt,
  });
}

class BackendSession {
  final String accessToken;
  final String? refreshToken;
  final BackendUser user;
  final int? expiresIn;

  BackendSession({
    required this.accessToken,
    this.refreshToken,
    required this.user,
    this.expiresIn,
  });

  bool get isExpired => false;
}

class BackendCountResponse {
  final int count;
  final dynamic data;
  BackendCountResponse(this.count, [this.data]);

  bool operator >=(num other) => count >= other;
  bool operator <=(num other) => count <= other;
  bool operator >(num other) => count > other;
  bool operator <(num other) => count < other;
  int operator +(num other) => (count + other).toInt();
  int operator -(num other) => (count - other).toInt();

  int toInt() => count;

  @override
  bool operator ==(Object other) {
    if (other is BackendCountResponse) return count == other.count;
    if (other is num) return count == other;
    return false;
  }

  @override
  int get hashCode => count.hashCode;

  @override
  String toString() => count.toString();
}

/// Client-side HTTP REST Request Builder (translates queries to NestJS REST calls)
class BackendQueryBuilder extends BackendFilterBuilder<dynamic> {
  BackendQueryBuilder(super.table);

  BackendFilterBuilder<List<Map<String, dynamic>>> select([
    String columns = '*',
  ]) {
    return super.select(columns);
  }

  BackendFilterBuilder<dynamic> insert(
    dynamic values, {
    String? onConflict,
    bool? ignoreDuplicates,
    dynamic defaultToNull,
  }) {
    action = 'insert';
    payload = values;
    if (onConflict != null) filters['onConflict'] = onConflict;
    return this;
  }

  BackendFilterBuilder<dynamic> upsert(
    dynamic values, {
    String? onConflict,
    bool? ignoreDuplicates,
    dynamic defaultToNull,
  }) {
    action = 'upsert';
    payload = values;
    if (onConflict != null) filters['onConflict'] = onConflict;
    return this;
  }

  BackendFilterBuilder<dynamic> update(dynamic values) {
    action = 'update';
    payload = values;
    return this;
  }

  BackendFilterBuilder<dynamic> delete() {
    action = 'delete';
    return this;
  }
}

class BackendStreamBuilder extends StreamView<List<Map<String, dynamic>>> {
  final BackendFilterBuilder parent;
  BackendStreamBuilder(this.parent, Stream<List<Map<String, dynamic>>> stream)
    : super(stream);

  BackendStreamBuilder eq(String column, dynamic value) {
    parent.eq(column, value);
    return this;
  }

  BackendStreamBuilder order(String column, {bool ascending = true}) {
    parent.order(column, ascending: ascending);
    return this;
  }
}

class BackendFilterBuilder<T> implements Future<T> {
  final String table;
  String action = 'select';
  String columns = '*';
  dynamic payload;
  final Map<String, dynamic> filters = {};
  int? limitVal;
  int? offsetVal;
  String? orderColumn;
  bool orderAsc = true;
  bool isSingle = false;
  bool isMaybeSingle = false;

  dynamic get error => null;

  BackendFilterBuilder(this.table);

  BackendFilterBuilder<List<Map<String, dynamic>>> select([
    String columns = '*',
  ]) {
    this.columns = columns;
    return BackendFilterBuilder<List<Map<String, dynamic>>>(table)
      ..action = action
      ..payload = payload
      ..columns = columns
      ..filters.addAll(filters)
      ..limitVal = limitVal
      ..offsetVal = offsetVal
      ..orderColumn = orderColumn
      ..orderAsc = orderAsc;
  }

  BackendFilterBuilder<T> eq(String column, dynamic value) {
    filters[column] = value;
    return this;
  }

  BackendFilterBuilder<T> neq(String column, dynamic value) {
    filters['${column}_neq'] = value;
    return this;
  }

  BackendFilterBuilder<T> gt(String column, dynamic value) {
    filters['${column}_gt'] = value;
    return this;
  }

  BackendFilterBuilder<T> gte(String column, dynamic value) {
    filters['${column}_gte'] = value;
    return this;
  }

  BackendFilterBuilder<T> lt(String column, dynamic value) {
    filters['${column}_lt'] = value;
    return this;
  }

  BackendFilterBuilder<T> lte(String column, dynamic value) {
    filters['${column}_lte'] = value;
    return this;
  }

  BackendFilterBuilder<T> like(String column, String pattern) {
    filters['${column}_like'] = pattern;
    return this;
  }

  BackendFilterBuilder<T> ilike(String column, String pattern) {
    filters['${column}_ilike'] = pattern;
    return this;
  }

  BackendFilterBuilder<T> isFilter(String column, dynamic value) {
    filters[column] = value;
    return this;
  }

  BackendFilterBuilder<T> inFilter(String column, List<dynamic> values) {
    filters['${column}_in'] = values;
    return this;
  }

  BackendFilterBuilder<T> contains(String column, dynamic value) {
    filters['${column}_contains'] = value;
    return this;
  }

  BackendFilterBuilder<T> containedBy(String column, dynamic value) {
    return this;
  }

  BackendFilterBuilder<T> not(String column, String operator, dynamic value) {
    filters['${column}_not_${operator}'] = value;
    return this;
  }

  BackendFilterBuilder<T> or(String filterQuery) {
    filters['_or'] = filterQuery;
    return this;
  }

  BackendFilterBuilder<T> filter(
    String column,
    String operator,
    dynamic value,
  ) {
    filters['${column}_${operator}'] = value;
    return this;
  }

  BackendFilterBuilder<T> match(Map<String, dynamic> query) {
    filters.addAll(query);
    return this;
  }

  BackendFilterBuilder<T> range(int from, int to) {
    offsetVal = from;
    limitVal = to - from + 1;
    return this;
  }

  BackendFilterBuilder<T> limit(int count) {
    limitVal = count;
    return this;
  }

  BackendFilterBuilder<T> order(
    String column, {
    bool ascending = true,
    bool nullsFirst = false,
  }) {
    orderColumn = column;
    orderAsc = ascending;
    return this;
  }

  BackendFilterBuilder<Map<String, dynamic>> single() {
    isSingle = true;
    return BackendFilterBuilder<Map<String, dynamic>>(table)
      ..action = action
      ..payload = payload
      ..columns = columns
      ..filters.addAll(filters)
      ..limitVal = limitVal
      ..offsetVal = offsetVal
      ..orderColumn = orderColumn
      ..orderAsc = orderAsc
      ..isSingle = true;
  }

  BackendFilterBuilder<Map<String, dynamic>?> maybeSingle() {
    isMaybeSingle = true;
    return BackendFilterBuilder<Map<String, dynamic>?>(table)
      ..action = action
      ..payload = payload
      ..columns = columns
      ..filters.addAll(filters)
      ..limitVal = limitVal
      ..offsetVal = offsetVal
      ..orderColumn = orderColumn
      ..orderAsc = orderAsc
      ..isMaybeSingle = true;
  }

  BackendFilterBuilder<dynamic> insert(
    dynamic values, {
    String? onConflict,
    bool? ignoreDuplicates,
    dynamic defaultToNull,
  }) {
    action = 'insert';
    payload = values;
    if (onConflict != null) filters['onConflict'] = onConflict;
    return this;
  }

  BackendFilterBuilder<dynamic> upsert(
    dynamic values, {
    String? onConflict,
    bool? ignoreDuplicates,
    dynamic defaultToNull,
  }) {
    action = 'upsert';
    payload = values;
    if (onConflict != null) filters['onConflict'] = onConflict;
    return this;
  }

  Future<BackendCountResponse> count([dynamic countType]) async {
    final dynamic list = await execute();
    final c = list is List ? list.length : (list is num ? list.toInt() : 0);
    return BackendCountResponse(c, list);
  }

  BackendStreamBuilder stream({required List<String> primaryKey}) {
    return BackendStreamBuilder(
      this,
      Stream.fromFuture(execute()).map((data) {
        if (data is List) {
          return data.whereType<Map<String, dynamic>>().toList();
        }
        return <Map<String, dynamic>>[];
      }),
    );
  }

  /// Maps legacy client table names directly to NestJS REST controller endpoints
  String _mapTableToEndpoint() {
    switch (table.toLowerCase()) {
      case 'workout_programs':
      case 'workout_program':
        return '/client/workout-programs';
      case 'workout_logs':
      case 'workout_log':
        return '/workouts/logs';
      case 'workout_daily_logs':
        return '/client/workout-daily-logs';
      case 'exercises':
      case 'exercise':
        return '/workouts/exercises';
      case 'meal_plans':
      case 'meal_plan':
        return '/client/meal-plans';
      case 'foods':
      case 'food':
        return '/nutrition/foods';
      case 'meal_logs':
      case 'meal_log':
        return '/nutrition/logs';
      case 'food_logs':
        return '/client/food-logs';
      case 'profiles':
      case 'user_profiles':
        return '/client/profiles';
      case 'wallets':
      case 'wallet':
        return '/wallet';
      case 'wallet_transactions':
      case 'transactions':
        return '/wallet/transactions';
      case 'trainers':
      case 'trainer_details':
        return '/trainers';
      case 'trainer_certificates':
      case 'certificates':
        return '/trainers/certificates';
      case 'trainer_reviews':
      case 'reviews':
        return '/trainers/reviews';
      case 'chat_conversations':
      case 'conversations':
        return '/chat/conversations';
      case 'chat_messages':
      case 'messages':
        return '/chat/messages';
      case 'notifications':
        return '/notifications';
      case 'achievements':
      case 'user_achievements':
        return '/gamification/achievements';
      default:
        return '/$table';
    }
  }

  Future<T> execute() async {
    final endpoint = _mapTableToEndpoint();

    try {
      if (action == 'select') {
        final queryParams = <String, dynamic>{
          if (limitVal != null) 'limit': limitVal,
          if (offsetVal != null) 'offset': offsetVal,
          if (orderColumn != null) 'orderBy': orderColumn,
          if (orderColumn != null) 'orderDir': orderAsc ? 'asc' : 'desc',
          ...filters,
        };

        final res = await ApiClient.instance.get<dynamic>(
          endpoint,
          queryParameters: queryParams,
        );

        dynamic data = res.data;
        if (data is Map && data['data'] != null) {
          data = data['data'];
        }
        if (data is Map && data['items'] is List) {
          data = data['items'];
        }

        if (isSingle) {
          if (data is List && data.isNotEmpty) {
            final first = data.first;
            return (first is Map ? Map<String, dynamic>.from(first) : first)
                as T;
          }
          if (data is Map) {
            return Map<String, dynamic>.from(data) as T;
          }
          throw BackendException('Row not found');
        }

        if (isMaybeSingle) {
          if (data is List && data.isNotEmpty) {
            final first = data.first;
            return (first is Map ? Map<String, dynamic>.from(first) : first)
                as T;
          }
          if (data is Map) {
            return Map<String, dynamic>.from(data) as T;
          }
          return null as T;
        }

        if (data is List) {
          final list = data
              .map((e) => e is Map ? Map<String, dynamic>.from(e) : e)
              .toList();
          try {
            return list as T;
          } catch (_) {
            return list.whereType<Map<String, dynamic>>().toList() as T;
          }
        }
        if (data is Map) {
          final map = Map<String, dynamic>.from(data);
          try {
            return [map] as T;
          } catch (_) {
            return map as T;
          }
        }
        return <Map<String, dynamic>>[] as T;
      } else if (action == 'insert' || action == 'upsert') {
        final res = await ApiClient.instance.post<dynamic>(
          endpoint,
          data: payload,
        );
        return _mutationResult(res.data);
      } else if (action == 'update') {
        final id = filters['id'] ?? (payload is Map ? payload['id'] : null);
        if (endpoint.startsWith('/client/') && id == null) {
          throw BackendException('شناسه رکورد برای ویرایش الزامی است');
        }
        final targetUrl = id != null ? '$endpoint/$id' : endpoint;
        final res = await ApiClient.instance.patch<dynamic>(
          targetUrl,
          data: payload,
          queryParameters: filters,
        );
        return _mutationResult(res.data);
      } else if (action == 'delete') {
        final id = filters['id'];
        final targetUrl = id != null ? '$endpoint/$id' : endpoint;
        final res = await ApiClient.instance.delete<dynamic>(
          targetUrl,
          queryParameters: filters,
        );
        return (res.data ?? []) as T;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('API request error [$action on $endpoint]: $e');
      }
      if (isSingle) throw BackendException(e.toString());
      // A failed request must reach callers so offline fallbacks and retries
      // cannot mistake a 404/500 for an empty table or a successful write.
      rethrow;
    }

    if (T.toString().contains('List')) {
      return <Map<String, dynamic>>[] as T;
    }
    return null as T;
  }

  T _mutationResult(dynamic data) {
    if (isSingle || isMaybeSingle) {
      if (data is List) {
        if (data.isNotEmpty)
          return Map<String, dynamic>.from(data.first as Map) as T;
        if (isMaybeSingle) return null as T;
        throw BackendException('Row not found');
      }
      if (data is Map) return Map<String, dynamic>.from(data) as T;
    }
    if (T.toString().startsWith('List<')) {
      if (data is Map)
        return <Map<String, dynamic>>[Map<String, dynamic>.from(data)] as T;
      if (data is List)
        return data.map((row) => Map<String, dynamic>.from(row as Map)).toList()
            as T;
      return <Map<String, dynamic>>[] as T;
    }
    return data as T;
  }

  @override
  Stream<T> asStream() => Stream.fromFuture(execute());

  @override
  Future<T> catchError(Function onError, {bool Function(Object error)? test}) =>
      execute().catchError(onError, test: test);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(T value) onValue, {
    Function? onError,
  }) => execute().then(onValue, onError: onError);

  @override
  Future<T> timeout(Duration timeLimit, {FutureOr<T> Function()? onTimeout}) =>
      execute().timeout(timeLimit, onTimeout: onTimeout);

  @override
  Future<T> whenComplete(FutureOr<void> Function() action) =>
      execute().whenComplete(action);
}

/// Client-side File Upload Helper using NestJS Storage API
class BackendStorage {
  static final BackendStorage instance = BackendStorage._();
  BackendStorage._();

  BackendStorageBucket from(String bucket) => BackendStorageBucket(bucket);
}

class BackendFileOptions {
  final int cacheControl;
  final String contentType;
  final bool upsert;

  const BackendFileOptions({
    this.cacheControl = 3600,
    this.contentType = 'image/jpeg',
    this.upsert = false,
  });
}

class BackendStorageBucket {
  final String bucket;
  BackendStorageBucket(this.bucket);

  String getPublicUrl(String path) {
    final cleanPath = path.startsWith('/') ? path.substring(1) : path;
    return '${AppConfig.apiBaseUrl}/storage/$bucket/$cleanPath';
  }

  Future<String> createSignedUrl(String path, int expiresIn) async {
    return getPublicUrl(path);
  }

  Future<String> upload(
    String path,
    dynamic file, [
    dynamic fileOptions,
  ]) async {
    try {
      FormData formData;
      if (file is List<int>) {
        formData = FormData.fromMap({
          'file': MultipartFile.fromBytes(file, filename: path),
          'bucket': bucket,
          'path': path,
        });
      } else if (file is Uint8List) {
        formData = FormData.fromMap({
          'file': MultipartFile.fromBytes(file, filename: path),
          'bucket': bucket,
          'path': path,
        });
      } else {
        final filePath = (file != null && (file as dynamic).path != null)
            ? (file as dynamic).path.toString()
            : file.toString();
        formData = FormData.fromMap({
          'file': await MultipartFile.fromFile(filePath, filename: path),
          'bucket': bucket,
          'path': path,
        });
      }

      final res = await ApiClient.instance.post<Map<String, dynamic>>(
        '/storage/upload',
        data: formData,
      );

      return res.data?['url']?.toString() ?? getPublicUrl(path);
    } catch (e) {
      if (kDebugMode) debugPrint('File upload error: $e');
      return getPublicUrl(path);
    }
  }

  Future<String> uploadBinary(
    String path,
    Uint8List data, {
    dynamic fileOptions,
  }) async {
    return upload(path, data, fileOptions);
  }

  Future<dynamic> remove(List<String> paths) async {
    try {
      await ApiClient.instance.post(
        '/storage/delete',
        data: {'paths': paths, 'bucket': bucket},
      );
    } catch (_) {}
  }

  Future<Uint8List> download(String path) async {
    try {
      final res = await ApiClient.instance.dio.get<List<int>>(
        getPublicUrl(path),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(res.data ?? []);
    } catch (e) {
      return Uint8List(0);
    }
  }
}

/// Client-side Realtime event listener backed by Socket.IO
class BackendRealtimeChannel {
  final String topic;

  BackendRealtimeChannel(this.topic);

  BackendRealtimeChannel on(String event, dynamic filter, Function callback) {
    SocketService.instance.on(event, (data) {
      callback(data);
    });
    return this;
  }

  BackendRealtimeChannel onPostgresChanges({
    required dynamic event,
    String? schema,
    String? table,
    dynamic filter,
    required void Function(BackendPostgresChangePayload payload) callback,
  }) {
    final eventName = event.toString().split('.').last;
    final socketEvent = table != null ? '$table:$eventName' : 'database_change';
    SocketService.instance.on(socketEvent, (data) {
      final payload = BackendPostgresChangePayload(
        eventType: eventName,
        newRecord: data is Map ? Map<String, dynamic>.from(data) : {},
        raw: data is Map ? Map<String, dynamic>.from(data) : null,
      );
      callback(payload);
    });
    return this;
  }

  BackendRealtimeChannel subscribe([Function? callback]) {
    SocketService.instance.emit('join_channel', {'channel': topic});
    if (callback != null) {
      callback('SUBSCRIBED', null);
    }
    return this;
  }

  Future<void> unsubscribe() async {
    SocketService.instance.emit('leave_channel', {'channel': topic});
  }

  Future<void> send({
    required String type,
    required String event,
    Map<String, dynamic>? payload,
  }) async {
    SocketService.instance.emit(event, payload ?? {});
  }
}

class BackendPostgresChangeFilter {
  final dynamic type;
  final String? column;
  final dynamic value;
  final String? event;
  final String? schema;
  final String? table;
  final String? filter;

  const BackendPostgresChangeFilter({
    this.type,
    this.column,
    this.value,
    this.event,
    this.schema,
    this.table,
    this.filter,
  });
}

enum PostgresChangeFilterType { eq, neq, gt, gte, lt, lte, inFilter }

enum PostgresChangeEvent { all, insert, update, delete }

class BackendPostgresChangePayload {
  final String eventType;
  final Map<String, dynamic> newRecord;
  final Map<String, dynamic> oldRecord;
  final Map<String, dynamic>? raw;

  BackendPostgresChangePayload({
    required this.eventType,
    this.newRecord = const {},
    this.oldRecord = const {},
    this.raw,
  });

  Map<String, dynamic> get newRecordMap => newRecord;
}

class BackendFunctions {
  static final BackendFunctions instance = BackendFunctions._();
  BackendFunctions._();

  Future<BackendFunctionResponse> invoke(
    String functionName, {
    dynamic body,
    Map<String, String>? headers,
    dynamic method,
  }) async {
    try {
      final res = await ApiClient.instance.post<dynamic>(
        '/functions/$functionName',
        data: body,
      );
      return BackendFunctionResponse(
        data: res.data,
        status: res.statusCode ?? 200,
      );
    } catch (e) {
      return BackendFunctionResponse(data: null, status: 500, error: e);
    }
  }
}

class BackendFunctionResponse {
  final dynamic data;
  final int status;
  final dynamic error;

  BackendFunctionResponse({this.data, required this.status, this.error});
}

class BackendException implements Exception {
  final String message;
  final String? code;
  final dynamic details;
  final String? hint;

  BackendException(this.message, {this.code, this.details, this.hint});

  @override
  String toString() => 'BackendException: $message (code: $code, hint: $hint)';
}

// Aliases for compatibility
typedef User = BackendUser;
typedef Session = BackendSession;
typedef AuthChangeEvent = BackendAuthEvent;
typedef AuthState = BackendAuthState;
typedef RealtimeChannel = BackendRealtimeChannel;
typedef PostgresChangeFilter = BackendPostgresChangeFilter;
typedef PostgresChangePayload = BackendPostgresChangePayload;
typedef PostgresChangesPayload = BackendPostgresChangePayload;
typedef PostgrestFilterBuilder<T> = BackendFilterBuilder<T>;
typedef PostgrestTransformBuilder<T> = BackendFilterBuilder<T>;
typedef FileOptions = BackendFileOptions;
typedef FunctionResponse = BackendFunctionResponse;
typedef PostgrestList = List<Map<String, dynamic>>;
typedef PostgrestMap = Map<String, dynamic>;
typedef AuthResponse = BackendSessionResponse;
typedef GymBackendException = BackendException;
typedef GymBackendBackendException = BackendException;
typedef GymBackendBackendBackendException = BackendException;
