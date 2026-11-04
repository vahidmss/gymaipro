import 'dart:async';
import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';
import 'package:gymaipro/chat/models/user_chat_message.dart';
import 'package:gymaipro/chat/services/chat_cache_service.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/socket_service.dart';

class ChatService {
  final _api = ApiClient.instance;
  final _cache = ChatCacheService();
  String? get _me => GymBackend.instance.client.auth.currentUser?.id;
  final _conversationIds = <String, String>{};
  bool _networkFailure(Object error) => error is DioException && error.response == null;
  Future<ChatConversation?> getConversationByUserId(String otherUserId) async {
    final owner = _me;
    if (owner == null) return null;
    final response = await _api.post<Map<String, dynamic>>('/chat/conversations/direct/$otherUserId');
    if (_me != owner) return null;
    final conversation = ChatConversation.fromJson(response.data!);
    _conversationIds['${owner}_$otherUserId'] = conversation.id;
    return conversation;
  }
  Future<void> ensureConversationExists(String otherUserId) async { await getConversationByUserId(otherUserId); }
  Future<List<ChatConversation>> getConversations() async {
    final owner = _me;
    if (owner == null) return [];
    try {
      final response = await _api.get<List<dynamic>>('/chat/conversations');
      if (_me != owner) return [];
      final rows = response.data!.map((r) => ChatConversation.fromJson(Map<String, dynamic>.from(r as Map))).toList();
      await _cache.persistConversations(rows);
      return _me == owner ? rows : [];
    } catch (error) {
      if (!_networkFailure(error)) rethrow;
      final rows = await _cache.loadConversationsDisk();
      return _me == owner ? rows : [];
    }
  }
  Stream<ChatConversation> subscribeToConversations() {
    late StreamController<ChatConversation> controller;
    StreamSubscription<Map<String, dynamic>>? sub;
    final owner = _me;
    controller = StreamController<ChatConversation>(onListen: () {
      sub = SocketService.instance.eventStream.listen((event) {
        if (_me != owner || controller.isClosed) return;
        if (event['event'] == 'conversation_changed') {
          controller.add(ChatConversation.fromJson(Map<String, dynamic>.from(event['data'] as Map)));
        } else if (event['event'] == 'connected') {
          unawaited(() async {
            try {
              for (final row in await getConversations()) {
                if (_me == owner && !controller.isClosed) controller.add(row);
              }
            } catch (error, stack) { if (!controller.isClosed) controller.addError(error, stack); }
          }());
        }
      });
      unawaited(SocketService.instance.connect());
    }, onCancel: () => sub?.cancel());
    return controller.stream;
  }
  Future<List<ChatMessage>> getMessages(String otherUserId, {int limit = 50, int loadedFromEnd = 0, int offset = 0}) async {
    final owner = _me;
    if (owner == null) return [];
    try {
      final conv = await getConversationByUserId(otherUserId);
      if (conv == null) return [];
      final messages = await getMessagesByConversationId(conv.id, limit: limit, offset: offset > 0 ? offset : loadedFromEnd);
      if (_me != owner) return [];
      if (offset == 0 && loadedFromEnd == 0) saveCachedMessages(otherUserId, messages);
      return messages;
    } catch (error) {
      if (!_networkFailure(error)) rethrow;
      final messages = await _cache.loadMessagesDisk(otherUserId);
      return _me == owner ? messages : [];
    }
  }
  Future<List<ChatMessage>> getMessagesByConversationId(String id, {int limit = 50, int loadedFromEnd = 0, int offset = 0}) async {
    final owner = _me;
    final response = await _api.get<Map<String, dynamic>>('/chat/conversations/$id/messages',
      queryParameters: {'limit': limit, 'offset': offset > 0 ? offset : loadedFromEnd, 'with_tombstones': true});
    if (_me != owner) return [];
    return (response.data!['items'] as List).map((r) => ChatMessage.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }
  Stream<ChatMessage> subscribeToMessages(String otherUserId, {String? conversationId}) {
    late StreamController<ChatMessage> controller;
    StreamSubscription<Map<String, dynamic>>? subscription;
    final owner = _me;
    String? joined;
    var cancelled = false;
    final known = {for (final message in getCachedMessages(otherUserId)) message.id: message};
    void receive(ChatMessage message) {
      final previous = known[message.id];
      known[message.id] = message;
      if (previous?.updatedAt == message.updatedAt && previous?.isRead == message.isRead && previous?.isDeleted == message.isDeleted) return;
      if (!cancelled && _me == owner) controller.add(message);
    }
    controller = StreamController<ChatMessage>(onListen: () {
      subscription = SocketService.instance.eventStream.listen((event) {
        if (cancelled || _me != owner || joined == null) return;
        final raw = event['data'];
        if (raw is! Map) return;
        final data = Map<String, dynamic>.from(raw);
        if ((data['conversation_id'] ?? data['conversationId']) != joined) return;
        if (event['event'] == 'room_joined') {
          unawaited(() async {
            try {
              for (final message in await getMessagesByConversationId(joined!, limit: 100)) { receive(message); }
            } catch (error, stack) { if (!cancelled) controller.addError(error, stack); }
          }());
        } else if (['new_message', 'message_updated'].contains(event['event'])) {
          receive(ChatMessage.fromJson(data));
        } else if (event['event'] == 'messages_read' && data['reader_id'] != owner) {
          for (final message in known.values.toList()) {
            if (message.senderId == owner && !message.isRead) receive(message.copyWith(isRead: true));
          }
        }
      });
      unawaited(() async {
        try {
          joined = conversationId ?? (await getConversationByUserId(otherUserId))?.id;
          if (cancelled || _me != owner || joined == null) return;
          SocketService.instance.joinRoom(joined!);
        } catch (error, stack) { if (!cancelled) controller.addError(error, stack); }
      }());
    }, onCancel: () async { cancelled = true; await subscription?.cancel(); if (joined != null) SocketService.instance.leaveRoom(joined!); });
    return controller.stream;
  }
  Future<ChatMessage> sendMessage({required String receiverId, required String message, String messageType = 'text',
    String? attachmentUrl, String? attachmentType, String? attachmentName, int? attachmentSize, int? durationSeconds}) async {
    final conv = await getConversationByUserId(receiverId);
    if (conv == null) throw StateError('Authentication required');
    final response = await _api.post<Map<String, dynamic>>('/chat/conversations/${conv.id}/messages', data: {
      'message': message, 'message_type': messageType, 'attachment_url': attachmentUrl, 'attachment_type': attachmentType,
      'attachment_name': attachmentName, 'attachment_size': attachmentSize, 'duration_seconds': durationSeconds,
      'client_message_id': const Uuid().v4(),
    });
    return ChatMessage.fromJson(response.data!);
  }
  Future<void> deleteMessage(String id) async { await _api.delete<dynamic>('/chat/messages/$id'); }
  Future<void> editMessage(String id, String text) async { await _api.patch<dynamic>('/chat/messages/$id', data: {'message': text}); }
  Future<void> markConversationAsRead(String id) async { await _api.patch<dynamic>('/chat/conversations/$id/read'); }
  Future<void> deleteConversation(String id) async {
    final owner = _me;
    await _api.delete<dynamic>('/chat/conversations/$id');
    if (_me != owner) return;
    final rows = _cache.getConversationsMemory().where((c) => c.id != id).toList();
    await _cache.persistConversations(rows);
    for (final entry in _conversationIds.entries.where((e) => e.value == id)) {
      final prefix = '${owner}_';
      if (entry.key.startsWith(prefix)) saveCachedMessages(entry.key.substring(prefix.length), []);
    }
  }
  List<ChatMessage> getCachedMessages(String otherUserId) => _cache.getMessagesMemory(otherUserId);
  void saveCachedMessages(String otherUserId, List<ChatMessage> messages) {
    final sorted = [...messages]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _cache.setMessagesMemory(otherUserId, sorted); unawaited(_cache.persistMessages(otherUserId, sorted));
  }
  Future<void> clearAllCaches({String? forUserId}) async {
    await _cache.clearForUser(forUserId ?? _me); ChatCacheService.clearAllMemory(); _conversationIds.clear();
  }
}
