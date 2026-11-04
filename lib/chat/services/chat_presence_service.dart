import 'dart:async';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';

class ChatPresenceService {
  factory ChatPresenceService() => _instance;
  ChatPresenceService._internal();
  static final _instance = ChatPresenceService._internal();
  final _api = ApiClient.instance;
  final _timers = <String, Timer>{};
  Duration heartbeatInterval = const Duration(seconds: 20);
  Duration activeThreshold = const Duration(seconds: 45);
  Future<void> _set(String userId, String conversationId, bool active) async {
    if (GymBackend.instance.client.auth.currentUser?.id != userId) return;
    try { await _api.post<dynamic>('/chat/presence', data: {'conversation_id': conversationId, 'is_active': active}); }
    catch (_) { /* Presence expires on the server when the network is unavailable. */ }
  }
  Future<void> markUserAsActiveInChat({required String userId, required String conversationId}) => _set(userId, conversationId, true);
  Future<void> markUserAsInactiveInChat({required String userId, required String conversationId}) => _set(userId, conversationId, false);
  void startHeartbeat({required String userId, required String conversationId}) {
    stopHeartbeat(conversationId: conversationId);
    _timers[conversationId] = Timer.periodic(heartbeatInterval, (timer) {
      if (GymBackend.instance.client.auth.currentUser?.id != userId) { timer.cancel(); _timers.remove(conversationId); return; }
      unawaited(_set(userId, conversationId, true));
    });
    unawaited(_set(userId, conversationId, true));
  }
  void stopHeartbeat({required String conversationId}) { _timers.remove(conversationId)?.cancel(); }
  Future<void> markAllInactiveForCurrentUser() async {
    for (final timer in _timers.values) { timer.cancel(); } _timers.clear();
    try { await _api.delete<dynamic>('/chat/presence'); } catch (_) {}
  }
  Future<List<Map<String, dynamic>>> _list({String? conversationId, String? userId}) async {
    final response = await _api.get<List<dynamic>>('/chat/presence', queryParameters: {
      if (conversationId != null) 'conversation_id': conversationId, if (userId != null) 'user_id': userId});
    return response.data!.map((r) => Map<String, dynamic>.from(r as Map)).toList();
  }
  Future<bool> areBothUsersActiveInChat({required String conversationId, required String user1Id, required String user2Id}) async {
    final ids = await getActiveUsersInConversation(conversationId); return ids.contains(user1Id) && ids.contains(user2Id);
  }
  Future<String?> getUserActiveConversation(String userId) async {
    final rows = await _list(userId: userId); return rows.isEmpty ? null : rows.first['conversationId'] as String?;
  }
  Future<Set<String>> getActiveUsersInConversation(String conversationId) async {
    final rows = await _list(conversationId: conversationId); return rows.map((r) => r['userId'] as String).toSet();
  }
  // TTL is applied in every server read; clients never delete other users' presence.
  Future<void> cleanupOldPresence() async {}
  Future<void> cleanupInactivePresence() async {}
  Future<void> clearAllPresence() => markAllInactiveForCurrentUser();
  Future<bool> isUserActiveInChat(String userId) async => (await _list(userId: userId)).isNotEmpty;
  Future<Map<String, dynamic>> getPresenceStats() async {
    final rows = await _list();
    final rooms = <String, List<String>>{};
    for (final row in rows) { rooms.putIfAbsent(row['conversationId'] as String, () => []).add(row['userId'] as String); }
    return {'activeConversations': rooms.length, 'activeUsers': rows.map((r) => r['userId']).toSet().length, 'conversations': rooms};
  }
}
