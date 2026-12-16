import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:gymaipro/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();
  io.Socket? _socket;
  String? _token;
  String? _userId;
  bool _isConnected = false;
  bool _enabled = false;
  int _generation = 0;
  bool get isConnected => _isConnected;
  final _rooms = <String, int>{};
  final _handlers = <String, Set<void Function(dynamic)>>{};
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _presenceController = StreamController<Map<String, dynamic>>.broadcast();
  final _typingController = StreamController<Map<String, dynamic>>.broadcast();
  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messageStream => _messageController.stream;
  Stream<Map<String, dynamic>> get presenceStream => _presenceController.stream;
  Stream<Map<String, dynamic>> get typingStream => _typingController.stream;
  Stream<Map<String, dynamic>> get eventStream => _eventController.stream;

  Future<void> connect({String? accessToken, String? userId}) async {
    _enabled = true;
    final generation = ++_generation;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _generation) return;
    final token = accessToken ?? prefs.getString('access_token');
    if (token == null || token.isEmpty) { disconnect(); return; }
    try {
      userId ??= (jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(token.split('.')[1])))) as Map)['sub']?.toString();
    } catch (_) { disconnect(); return; }
    if (_socket != null && token == _token) { if (!_isConnected) _socket!.connect(); return; }
    _socket?.dispose();
    if (userId != null && _userId != null && userId != _userId) { _rooms.clear(); _handlers.clear(); }
    _userId = userId ?? _userId;
    _token = token;
    _isConnected = false;
    final socket = io.io('${AppConfig.socketBaseUrl}/chat', {
      'transports': ['websocket'], 'autoConnect': false, 'forceNew': true, 'auth': {'token': token},
    });
    _socket = socket;
    socket.onConnect((_) {
      if (!identical(_socket, socket)) return;
      _isConnected = true;
      for (final room in _rooms.keys.toList()) { _join(socket, room); }
      _eventController.add({'event': 'connected'});
    });
    socket.onDisconnect((_) { if (identical(_socket, socket)) _isConnected = false; });
    socket.onConnectError((error) { if (kDebugMode) debugPrint('Socket connection unavailable'); });
    for (final name in ['new_message', 'message_updated', 'messages_read', 'conversation_changed',
      'conversation_deleted', 'chat_presence_changed', 'social_changed', 'notification_changed', 'finance_changed', 'presence_update', 'user_typing']) {
      socket.on(name, (dynamic raw) {
        if (!identical(_socket, socket) || raw is! Map) return;
        final data = Map<String, dynamic>.from(raw);
        _eventController.add({'event': name, 'data': data});
        if (name == 'new_message') _messageController.add(data);
        if (name == 'presence_update') _presenceController.add(data);
        if (name == 'user_typing') _typingController.add(data);
      });
    }
    for (final entry in _handlers.entries) { for (final handler in entry.value) { socket.on(entry.key, handler); } }
    socket.connect();
  }
  void sessionChanged(String? token, {String? userId}) {
    if (token == null) { disconnect(); return; }
    if (_enabled) unawaited(connect(accessToken: token, userId: userId));
  }
  void joinRoom(String id) {
    _rooms.update(id, (count) => count + 1, ifAbsent: () => 1);
    if (_isConnected && _socket != null) _join(_socket!, id);
    else unawaited(connect());
  }
  void _join(io.Socket socket, String room) {
    socket.emitWithAck('join_room', {'conversationId': room}, ack: (dynamic reply) {
      if (identical(_socket, socket) && _rooms.containsKey(room) && reply is Map && reply['joined'] == room) {
        _eventController.add({'event': 'room_joined', 'data': {'conversation_id': room}});
      }
    });
  }
  void leaveRoom(String id) {
    final count = _rooms[id];
    if (count == null) return;
    if (count > 1) { _rooms[id] = count - 1; return; }
    _rooms.remove(id);
    _socket?.emit('leave_room', {'conversationId': id});
  }
  void sendTyping(String id, bool typing) => _socket?.emit('typing', {'conversationId': id, 'isTyping': typing});
  void sendMessage({required String conversationId, String? text, String? mediaUrl, String? mediaType}) {
    _socket?.emit('send_message', {'conversationId': conversationId, 'text': text, 'mediaUrl': mediaUrl, 'mediaType': mediaType});
  }
  void on(String event, void Function(dynamic) handler) {
    final handlers = _handlers.putIfAbsent(event, () => {});
    if (handlers.add(handler)) _socket?.on(event, handler);
  }
  void off(String event, [void Function(dynamic)? handler]) {
    if (handler == null) { _handlers.remove(event); _socket?.off(event); }
    else { _handlers[event]?.remove(handler); _socket?.off(event, handler); }
  }
  void emit(String event, [dynamic data]) => _socket?.emit(event, data);
  void disconnect() {
    _generation++;
    _socket?.dispose(); _socket = null; _token = null; _userId = null; _isConnected = false;
    _rooms.clear(); _handlers.clear();
  }
}
