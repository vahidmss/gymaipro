import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

class SocketService {
  SocketService._();
  static final SocketService instance = SocketService._();

  io.Socket? _socket;
  bool _isConnected = false;

  bool get isConnected => _isConnected;

  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messageStream => _messageController.stream;

  final _presenceController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get presenceStream => _presenceController.stream;

  final _typingController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get typingStream => _typingController.stream;

  Future<void> connect() async {
    if (_socket != null && _isConnected) return;

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('access_token');

    final serverUrl = AppConfig.socketBaseUrl;

    _socket = io.io(
      '$serverUrl/chat',
      io.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setAuth({'token': token ?? ''})
          .build(),
    );

    _socket!.onConnect((_) {
      _isConnected = true;
      if (kDebugMode) debugPrint('🟢 Socket.IO Connected to NestJS');
    });

    _socket!.onDisconnect((_) {
      _isConnected = false;
      if (kDebugMode) debugPrint('🔴 Socket.IO Disconnected');
    });

    _socket!.onConnectError((err) {
      if (kDebugMode) debugPrint('⚠️ Socket.IO Connect Error: $err');
    });

    _socket!.on('new_message', (data) {
      if (data is Map<String, dynamic>) {
        _messageController.add(data);
      }
    });

    _socket!.on('presence_update', (data) {
      if (data is Map<String, dynamic>) {
        _presenceController.add(data);
      }
    });

    _socket!.on('user_typing', (data) {
      if (data is Map<String, dynamic>) {
        _typingController.add(data);
      }
    });

    _socket!.connect();
  }

  void joinRoom(String conversationId) {
    _socket?.emit('join_room', {'conversationId': conversationId});
  }

  void leaveRoom(String conversationId) {
    _socket?.emit('leave_room', {'conversationId': conversationId});
  }

  void sendTyping(String conversationId, bool isTyping) {
    _socket?.emit('typing', {
      'conversationId': conversationId,
      'isTyping': isTyping,
    });
  }

  void sendMessage({
    required String conversationId,
    String? text,
    String? mediaUrl,
    String? mediaType,
  }) {
    _socket?.emit('send_message', {
      'conversationId': conversationId,
      'text': text,
      'mediaUrl': mediaUrl,
      'mediaType': mediaType,
    });
  }

  void on(String event, void Function(dynamic) handler) {
    _socket?.on(event, handler);
  }

  void off(String event, [void Function(dynamic)? handler]) {
    _socket?.off(event, handler);
  }

  void emit(String event, [dynamic data]) {
    _socket?.emit(event, data);
  }

  void disconnect() {
    _socket?.disconnect();
    _socket = null;
    _isConnected = false;
  }
}
