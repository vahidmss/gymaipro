import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:gymaipro/core/user_facing_error.dart';

/// Financial writes are commands. Prices, balances and grants belong to NestJS.
class FinanceApi {
  static final Map<String, Future<Map<String, dynamic>>> _pending = {};
  static String _path(String path) =>
      path.startsWith('/') ? path : '/finance/$path';
  static String message(Object error) {
    return UserFacingError.message(
      error,
      fallback: 'ارتباط با سرویس مالی انجام نشد؛ دوباره تلاش کنید',
    );
  }

  static void _sameUser(String? user) {
    if (GymBackend.instance.client.auth.currentUser?.id != user) {
      throw BackendException('حساب کاربری هنگام درخواست تغییر کرد');
    }
  }

  static Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    final user = GymBackend.instance.client.auth.currentUser?.id;
    final result = await ApiClient.instance.get<Map<String, dynamic>>(
      _path(path),
      queryParameters: query,
    );
    _sameUser(user);
    return result.data ?? {};
  }

  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body,
  ) async {
    final user = GymBackend.instance.client.auth.currentUser?.id;
    final result = await ApiClient.instance.post<Map<String, dynamic>>(
      _path(path),
      data: {...body, if (user != null) 'expectedUserId': user},
    );
    _sameUser(user);
    return result.data ?? {};
  }

  /// The same intent keeps its key across network failures and app restarts.
  /// Concurrent taps share one request. A completed intent permits a new purchase.
  static Future<Map<String, dynamic>> command(
    String path,
    Map<String, dynamic> body,
  ) {
    final user = GymBackend.instance.client.auth.currentUser?.id;
    if (user == null)
      return Future.value({'success': false, 'error': 'ابتدا وارد حساب شوید'});
    final canonical = jsonEncode(SplayTreeMap<String, dynamic>.from(body));
    final key =
        'finance_intent_${user}_${sha256.convert(utf8.encode('$path:$canonical'))}';
    return _pending.putIfAbsent(key, () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final saved = prefs.getString(key);
        Map<String, dynamic>? intent;
        if (saved != null) {
          try {
            intent = jsonDecode(saved) as Map<String, dynamic>;
          } catch (_) {}
        }
        final now = DateTime.now().millisecondsSinceEpoch;
        if (intent == null ||
            intent['id'] is! String ||
            intent['at'] is! num ||
            now < (intent['at'] as num).toInt() ||
            now - (intent['at'] as num).toInt() >
                const Duration(minutes: 15).inMilliseconds) {
          intent = {
            'id': const Uuid().v4(),
            'at': DateTime.now().millisecondsSinceEpoch,
          };
          await prefs.setString(key, jsonEncode(intent));
        }
        _sameUser(user);
        final result = await post(path, {...body, 'requestKey': intent['id']});
        final status = result['status']?.toString();
        final isTerminal = status == 'completed' ||
            status == 'refunded' ||
            status == 'failed' ||
            status == 'cancelled';
        if (isTerminal || (result['success'] == true && path != 'checkout')) {
          await prefs.remove(key);
        } else if (path == 'checkout') {
          final txId = (result['transaction_id'] ?? result['id'])?.toString();
          if (txId != null && txId.isNotEmpty) {
            intent['transactionId'] = txId;
            await prefs.setString(key, jsonEncode(intent));
          }
        }
        return result;
      } catch (error) {
        return {'success': false, 'error': message(error)};
      } finally {
        _pending.remove(key);
      }
    });
  }

  static Future<void> clearIntentForTransaction(String transactionId) async {
    if (transactionId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where((k) => k.startsWith('finance_intent_')).toList();
      for (final key in keys) {
        final raw = prefs.getString(key);
        if (raw == null) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic> &&
              decoded['transactionId']?.toString() == transactionId) {
            await prefs.remove(key);
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  static Future<Map<String, dynamic>> checkout(
    Map<String, dynamic> body,
  ) async {
    if (body['paymentMethod'] == 'direct' && !AppConfig.onlinePaymentEnabled) {
      return {'success': false, 'error': 'پرداخت آنلاین در این محیط فعال نیست'};
    }
    return command('checkout', body);
  }

  static Future<Map<String, dynamic>> verify(
    String transactionId, {
    String? trackId,
  }) async {
    try {
      final result = await post('orders/$transactionId/verify', {
        if (trackId != null) 'trackId': trackId,
      });
      final status = result['status']?.toString();
      if (status == 'completed' ||
          status == 'refunded' ||
          status == 'failed' ||
          status == 'cancelled') {
        await clearIntentForTransaction(transactionId);
      }
      return result;
    } catch (error) {
      return {'success': false, 'error': message(error)};
    }
  }

  static Future<bool> completed(String id) async {
    try {
      final receipt = await get('orders/$id');
      final status = receipt['status']?.toString();
      if (status == 'completed' ||
          status == 'refunded' ||
          status == 'failed' ||
          status == 'cancelled') {
        await clearIntentForTransaction(id);
      }
      return status == 'completed';
    } catch (_) {
      return false;
    }
  }

  /// A callback's success flag is never evidence of payment.
  static Future<Map<String, dynamic>> recoverReceipt(
    String id, {
    String? kind,
  }) async {
    var receipt = await get('orders/$id');
    if (kind != null && receipt['kind'] != kind)
      throw BackendException('نوع رسید پرداخت مطابقت ندارد');
    if (['pending', 'processing'].contains(receipt['status']) &&
        receipt['trackId'] != null) {
      final verified = await verify(id);
      if (verified['status'] != null) receipt = verified;
    } else if (['completed', 'refunded', 'failed', 'cancelled']
        .contains(receipt['status'])) {
      await clearIntentForTransaction(id);
    }
    return receipt;
  }
}
