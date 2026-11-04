import 'dart:async';
import 'package:gymaipro/chat/models/public_chat_message.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/socket_service.dart';

class PublicChatService {
  final _api = ApiClient.instance;
  Future<List<PublicChatMessage>> getMessages({int limit = 50, int offset = 0}) async {
    final response = await _api.get<Map<String, dynamic>>('/chat/public/messages', queryParameters: {'limit': limit, 'offset': offset});
    return (response.data!['items'] as List).map((r) => PublicChatMessage.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }
  Future<PublicChatMessage> sendMessage({required String message}) async {
    final response = await _api.post<Map<String, dynamic>>('/chat/public/messages', data: {'message': message});
    return PublicChatMessage.fromJson(response.data!);
  }
  Stream<PublicChatMessage> subscribeMessages() {
    late StreamController<PublicChatMessage> controller;
    StreamSubscription<Map<String, dynamic>>? subscription;
    String? joined;
    var cancelled = false;
    final owner = GymBackend.instance.client.auth.currentUser?.id;
    controller = StreamController<PublicChatMessage>(onListen: () {
      subscription = SocketService.instance.eventStream.listen((event) {
        if (GymBackend.instance.client.auth.currentUser?.id != owner) return;
        final data = event['data'];
        if (event['event'] == 'room_joined' && data is Map && data['conversation_id'] == joined) {
          unawaited(() async {
            try {
              for (final row in await getMessages(limit: 100)) {
                if (!cancelled && GymBackend.instance.client.auth.currentUser?.id == owner) controller.add(row);
              }
            } catch (error, stack) { if (!cancelled) controller.addError(error, stack); }
          }());
        }
        if (['new_message', 'message_updated'].contains(event['event']) && data is Map && data['is_public'] == true && !cancelled) {
          controller.add(PublicChatMessage.fromJson(Map<String, dynamic>.from(data)));
        }
      });
      unawaited(() async {
        try {
          final response = await _api.get<Map<String, dynamic>>('/chat/public/messages', queryParameters: {'limit': 1});
          if (cancelled || GymBackend.instance.client.auth.currentUser?.id != owner) return;
          joined = response.data!['conversationId'] as String;
          SocketService.instance.joinRoom(joined!);
        } catch (error, stack) { if (!cancelled) controller.addError(error, stack); }
      }());
    }, onCancel: () async {
      cancelled = true; await subscription?.cancel();
      if (joined != null) SocketService.instance.leaveRoom(joined!);
    });
    return controller.stream;
  }
  Future<void> deleteMessage(String id) async { await _api.delete<dynamic>('/chat/messages/$id'); }
  Future<int> getUnreadCount() async => ((await _api.get<Map<String, dynamic>>('/chat/public/unread')).data!['count'] as num).toInt();
  Future<void> markAsRead() async { await _api.post<dynamic>('/chat/public/read'); }
}
