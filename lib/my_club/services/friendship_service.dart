import 'dart:async';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/socket_service.dart';
import 'package:gymaipro/models/friendship_models.dart';
import 'package:gymaipro/user_profile/services/user_profile_service.dart';

class FriendshipService {
  static const searchMinLength = 3, searchResultLimit = 12;
  static final _api = ApiClient.instance;
  static Future<String> resolveAuthUserId(String id) => UserProfileService.resolveAuthUserId(id);
  static Future<List<UserProfile>> _users(String path, {Map<String, dynamic>? query}) async {
    final response = await _api.get<List<dynamic>>(path, queryParameters: query);
    return response.data!.map((r) => UserProfile.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }
  static Future<List<UserProfile>> searchUsers(String query) async {
    if (query.trim().length < searchMinLength) return [];
    return _users('/social/users', query: {'search': query.trim()});
  }
  static Future<List<UserProfile>> getSuggestedUsers() => _users('/social/users');
  static Future<void> sendFriendRequest(String target, {String? message}) async {
    final id = await resolveAuthUserId(target);
    await _api.post<dynamic>('/social/requests/$id', data: {'message': message});
  }
  static Future<List<FriendshipRequest>> _requests(String direction) async {
    final response = await _api.get<List<dynamic>>('/social/requests', queryParameters: {'direction': direction});
    return response.data!.map((r) => FriendshipRequest.fromJson(Map<String, dynamic>.from(r as Map))).toList();
  }
  static Future<List<FriendshipRequest>> getReceivedRequests() => _requests('received');
  static Future<List<FriendshipRequest>> getSentRequests() => _requests('sent');
  static Future<Map<String, dynamic>> _status(String target) async {
    final id = await resolveAuthUserId(target);
    return (await _api.get<Map<String, dynamic>>('/social/status/$id')).data!;
  }
  static Future<String?> getPendingSentRequestId(String target) async {
    final row = await _status(target);
    return row['status'] == 'requestSent' ? row['request_id'] as String? : null;
  }
  static Future<void> cancelFriendRequestToUser(String target) async {
    final id = await getPendingSentRequestId(target);
    if (id == null) throw StateError('No pending request');
    await cancelFriendRequest(id);
  }
  static Future<void> acceptFriendRequestFromRequester(String target) async {
    final row = await _status(target);
    if (row['status'] != 'requestReceived') throw StateError('No pending request');
    await acceptFriendRequest(row['request_id'] as String);
  }
  static Future<void> _respond(String id, String action) async { await _api.post<dynamic>('/social/requests/$id/$action'); }
  static Future<void> acceptFriendRequest(String id) => _respond(id, 'accept');
  static Future<void> rejectFriendRequest(String id) => _respond(id, 'reject');
  static Future<void> cancelFriendRequest(String id) => _respond(id, 'cancel');
  static Future<List<UserProfile>> getFriends() => _users('/social/friends');
  static Future<void> removeFriend(String target) async {
    final id = await resolveAuthUserId(target); await _api.delete<dynamic>('/social/friends/$id');
  }
  static Future<FriendshipStatus> getFriendshipStatus(String target) async {
    final row = await _status(target);
    return FriendshipStatus.values.byName(row['status'] as String);
  }
  static Future<void> blockUser(String target) async {
    final id = await resolveAuthUserId(target); await _api.post<dynamic>('/social/blocks/$id');
  }
  static Future<void> unblockUser(String target) async {
    final id = await resolveAuthUserId(target); await _api.delete<dynamic>('/social/blocks/$id');
  }
  static Future<List<UserProfile>> getBlockedUsers() => _users('/social/blocks');
  static Future<FriendshipStats> getFriendshipStats() async {
    return FriendshipStats.fromJson((await _api.get<Map<String, dynamic>>('/social/stats')).data!);
  }
  static Stream<T> _watch<T>(Future<T> Function() load) {
    late StreamController<T> controller;
    StreamSubscription<Map<String, dynamic>>? subscription;
    final owner = GymBackend.instance.client.auth.currentUser?.id;
    var busy = false, again = false, cancelled = false;
    Future<void> reload() async {
      if (busy) { again = true; return; }
      busy = true;
      do {
        again = false;
        try {
          final result = await load();
          if (!cancelled && GymBackend.instance.client.auth.currentUser?.id == owner) controller.add(result);
        } catch (error, stack) { if (!cancelled) controller.addError(error, stack); }
      } while (again && !cancelled);
      busy = false;
    }
    controller = StreamController<T>(onListen: () {
      subscription = SocketService.instance.eventStream.where((e) => e['event'] == 'social_changed' || e['event'] == 'connected').listen((_) => unawaited(reload()));
      unawaited(SocketService.instance.connect()); unawaited(reload());
    }, onCancel: () async { cancelled = true; await subscription?.cancel(); });
    return controller.stream;
  }
  static Stream<List<FriendshipRequest>> watchReceivedRequests() => _watch(getReceivedRequests);
  static Stream<List<UserProfile>> watchFriends() => _watch(getFriends);
}
