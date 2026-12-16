import 'package:dio/dio.dart';
import 'package:gymaipro/admin/models/admin_console_models.dart';
import 'package:gymaipro/core/api_client.dart';

/// Unified NestJS `/admin/console/*` client.
class AdminConsoleService {
  AdminConsoleService._();

  static final AdminConsoleService instance = AdminConsoleService._();

  Dio get _dio => ApiClient.instance.dio;

  Map<String, dynamic> _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const <String, dynamic>{};
  }

  List<Map<String, dynamic>> _asList(Object? data) {
    if (data is! List) return const <Map<String, dynamic>>[];
    return data.map(_asMap).toList();
  }

  Future<AdminCommandSummary> getSummary() async {
    final res = await _dio.get<Object?>('/admin/console/summary');
    return AdminCommandSummary.fromJson(_asMap(res.data));
  }

  Future<AdminUser360Detail> getUser360(String userId) async {
    final res = await _dio.get<Object?>('/admin/console/users/$userId/detail');
    return AdminUser360Detail.fromJson(_asMap(res.data));
  }

  Future<void> moderateUser({
    required String userId,
    required String reason,
    String? role,
    bool? isBanned,
    bool? isActive,
  }) async {
    await _dio.patch<Object?>(
      '/admin/console/users/$userId/moderate',
      data: <String, dynamic>{
        if (role != null) 'role': role.toUpperCase(),
        if (isBanned != null) 'isBanned': isBanned,
        if (isActive != null) 'isActive': isActive,
        'reason': reason,
      },
    );
  }

  Future<AdminCustomExercisesResponse> listCustomExercises({
    String status = 'pending',
  }) async {
    final res = await _dio.get<Object?>(
      '/admin/console/custom-exercises',
      queryParameters: <String, dynamic>{'status': status},
    );
    return AdminCustomExercisesResponse.fromJson(_asMap(res.data));
  }

  Future<void> reviewCustomExercise({
    required String docId,
    required String decision,
    String? reason,
  }) async {
    await _dio.patch<Object?>(
      '/admin/console/custom-exercises/$docId/review',
      data: <String, dynamic>{
        'decision': decision,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  Future<AdminChannelsResponse> listChannels() async {
    final res = await _dio.get<Object?>('/admin/console/channels');
    return AdminChannelsResponse.fromJson(_asMap(res.data));
  }

  Future<void> toggleChannel({
    required String docId,
    required bool enabled,
    String? reason,
  }) async {
    await _dio.patch<Object?>(
      '/admin/console/channels/$docId/toggle',
      data: <String, dynamic>{
        'enabled': enabled,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  Future<void> deleteChannelPost({
    required String docId,
    String? reason,
  }) async {
    await _dio.delete<Object?>(
      '/admin/console/channel-posts/$docId',
      data: <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  Future<List<AdminReviewItem>> listReviews({String? search}) async {
    final res = await _dio.get<Object?>(
      '/admin/console/reviews',
      queryParameters: <String, dynamic>{
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    return _asList(res.data).map(AdminReviewItem.fromJson).toList();
  }

  Future<void> deleteReview({
    required String reviewId,
    String? reason,
  }) async {
    await _dio.delete<Object?>(
      '/admin/console/reviews/$reviewId',
      data: <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  Future<AdminCrashesResponse> listCrashes({
    String status = 'open',
    String platform = 'all',
    bool fatalOnly = false,
    String? search,
  }) async {
    final res = await _dio.get<Object?>(
      '/admin/console/crashes',
      queryParameters: <String, dynamic>{
        'status': status,
        'platform': platform,
        if (fatalOnly) 'fatalOnly': 'true',
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      },
    );
    return AdminCrashesResponse.fromJson(_asMap(res.data));
  }

  Future<void> triageCrash({
    required String crashId,
    required String status,
    String? notes,
  }) async {
    await _dio.patch<Object?>(
      '/admin/console/crashes/$crashId/triage',
      data: <String, dynamic>{
        'status': status,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
  }

  Future<int> upsertExercises(List<Map<String, dynamic>> items) async {
    final res = await _dio.post<Object?>(
      '/admin/console/exercises/upsert',
      data: <String, dynamic>{'items': items},
    );
    final map = _asMap(res.data);
    return (map['upserted'] as num?)?.toInt() ?? 0;
  }

  Future<({int total, List<AdminAuditEntry> items})> listAuditLogs({
    String module = 'all',
    String severity = 'all',
    String? search,
    int limit = 80,
    int offset = 0,
  }) async {
    final res = await _dio.get<Object?>(
      '/admin/console/audit',
      queryParameters: <String, dynamic>{
        'module': module,
        'severity': severity,
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
        'limit': limit,
        'offset': offset,
      },
    );
    final map = _asMap(res.data);
    return (
      total: (map['total'] as num?)?.toInt() ?? 0,
      items: _asList(map['items']).map(AdminAuditEntry.fromJson).toList(),
    );
  }

  Future<void> recordAudit({
    required String module,
    required String action,
    required String summary,
    String severity = 'info',
    String? targetType,
    String? targetId,
    String? reason,
    Map<String, dynamic>? beforeState,
    Map<String, dynamic>? afterState,
  }) async {
    try {
      await _dio.post<Object?>(
        '/admin/console/audit',
        data: <String, dynamic>{
          'module': module,
          'action': action,
          'severity': severity,
          'summary': summary,
          if (targetType != null) 'targetType': targetType,
          if (targetId != null) 'targetId': targetId,
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
          if (beforeState != null) 'beforeState': beforeState,
          if (afterState != null) 'afterState': afterState,
        },
      );
    } catch (_) {
      // Non-blocking audit hook for legacy client mutations
    }
  }
}
