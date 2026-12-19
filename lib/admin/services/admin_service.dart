import 'dart:convert';

import 'package:gymaipro/payment/services/finance_api.dart';
import 'package:gymaipro/core/api_client.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/navigation/utils/app_role.dart';
import 'package:gymaipro/profile/models/user_profile.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/core/backend_client.dart';

/// سرویس مدیریت ادمین
/// تمام عملیات‌های مدیریتی را انجام می‌دهد
class AdminService {
  final BackendClient _backend = GymBackend.instance.client;
  Future<List<Map<String, dynamic>>> _adminRows(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final owner = _backend.auth.currentUser?.id;
    final result = await ApiClient.instance.get<List<dynamic>>(
      path,
      queryParameters: query,
    );
    if (_backend.auth.currentUser?.id != owner)
      throw BackendException('Session changed during request');
    return (result.data ?? [])
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();
  }

  Future<Map<String, Map<String, dynamic>>> _fetchProfilesByIds(
    Iterable<String?> ids, {
    String columns = 'id, username, first_name, last_name',
  }) async {
    final values = ids
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    final result = <String, Map<String, dynamic>>{};
    for (var i = 0; i < values.length; i += 200) {
      final rows = await _adminRows('/admin/users', {
        'ids': jsonEncode(values.skip(i).take(200).toList()),
        'limit': 200,
      });
      for (final row in rows) {
        result[row['id'] as String] = row;
      }
    }
    return result;
  }

  List<Map<String, dynamic>> _attachProfileFields(
    List<Map<String, dynamic>> items, {
    required Map<String, Map<String, dynamic>> profilesById,
    required String idField,
    required String profileField,
  }) {
    return items.map((item) {
      final userId = item[idField] as String?;
      return {
        ...item,
        profileField: userId != null ? profilesById[userId] : null,
      };
    }).toList();
  }

  List<Map<String, dynamic>> _attachAdminAndTargetProfiles(
    List<Map<String, dynamic>> items,
    Map<String, Map<String, dynamic>> profilesById,
  ) {
    return items.map((item) {
      final adminId = item['admin_id'] as String?;
      final targetUserId = item['target_user_id'] as String?;
      return {
        ...item,
        'admin': adminId != null ? profilesById[adminId] : null,
        'target_user': targetUserId != null ? profilesById[targetUserId] : null,
      };
    }).toList();
  }

  /// بررسی اینکه آیا کاربر ادمین است یا نه
  /// از SimpleProfileService استفاده می‌کند (همان روشی که در منو کار می‌کند)
  Future<bool> isAdmin() async {
    try {
      return await verifyAdminAccess();
    } catch (e) {
      debugPrint('AdminService.isAdmin error: $e');
      final cachedRole = SimpleProfileService.cachedRole;
      return cachedRole != null && AppRole.isAdmin(cachedRole);
    }
  }

  /// بررسی دسترسی ادمین با انتشار خطای شبکه برای تمایز خطا از عدم دسترسی
  Future<bool> verifyAdminAccess() async {
    final user = _backend.auth.currentUser;
    if (user == null) {
      return false;
    }

    final profile = await SimpleProfileService.getCurrentProfile();
    if (profile == null) {
      final cachedRole = SimpleProfileService.cachedRole;
      if (cachedRole != null) return AppRole.isAdmin(cachedRole);
      return false;
    }

    final role = profile['role'] as String?;
    return AppRole.isAdmin(role);
  }

  // ==================== مدیریت کاربران ====================

  /// دریافت لیست تمام کاربران
  Future<List<UserProfile>> getAllUsers({
    String? searchQuery,
    String? roleFilter,
    int limit = 50,
    int offset = 0,
  }) async {
    final rows = await _adminRows('/admin/users', {
      'limit': limit,
      'offset': offset,
      if (searchQuery != null && searchQuery.isNotEmpty) 'search': searchQuery,
      if (roleFilter != null && roleFilter.isNotEmpty) 'role': roleFilter,
    });
    return rows.map(UserProfile.fromJson).toList();
  }

  /// دریافت تعداد کل کاربران
  Future<int> getTotalUsersCount({String? roleFilter}) async {
    final result = await FinanceApi.get(
      '/admin/users/count',
      query: {
        if (roleFilter != null && roleFilter.isNotEmpty) 'role': roleFilter,
      },
    );
    return (result['count'] as num).toInt();
  }

  /// دریافت اطلاعات کامل یک کاربر
  Future<UserProfile?> getUserById(String userId) async =>
      UserProfile.fromJson(await FinanceApi.get('/admin/users/$userId'));

  /// تغییر نقش کاربر
  Future<bool> updateUserRole(String userId, String newRole) async {
    await ApiClient.instance.patch<dynamic>(
      '/admin/users/$userId',
      data: {'role': newRole},
    );
    return true;
  }

  /// حذف اکانت کاربر
  Future<bool> deleteUserAccount(String userId) async {
    await ApiClient.instance.delete<dynamic>('/admin/users/$userId');
    return true;
  }

  /// مسدود کردن کاربر
  Future<bool> banUser(String userId, {String? reason}) async {
    await ApiClient.instance.patch<dynamic>(
      '/admin/users/$userId',
      data: {'is_banned': true, if (reason != null) 'reason': reason},
    );
    return true;
  }

  /// رفع مسدودیت کاربر
  Future<bool> unbanUser(String userId) async {
    await ApiClient.instance.patch<dynamic>(
      '/admin/users/$userId',
      data: {'is_banned': false},
    );
    return true;
  }

  // ==================== مدیریت بلاک چت عمومی ====================

  /// مسدود کردن کاربر در چت عمومی برای مدت مشخص (مثلاً 3 روز)
  Future<bool> blockUserInPublicChat({
    required String userId,
    required Duration duration,
    required String reason,
  }) async {
    try {
      await ApiClient.instance.patch<dynamic>(
        '/chat/public/moderation/$userId',
        data: {
          'blocked_until': DateTime.now()
              .toUtc()
              .add(duration)
              .toIso8601String(),
          'reason': reason,
        },
      );

      return true;
    } catch (e) {
      debugPrint('AdminService.blockUserInPublicChat error: $e');
      return false;
    }
  }

  /// رفع بلاک چت عمومی
  Future<bool> unblockUserInPublicChat(String userId) async {
    try {
      await ApiClient.instance.patch<dynamic>(
        '/chat/public/moderation/$userId',
        data: {'blocked_until': null},
      );
      return true;
    } catch (e) {
      debugPrint('AdminService.unblockUserInPublicChat error: $e');
      return false;
    }
  }

  /// دریافت لیست کاربران مسدود در چت عمومی
  Future<List<Map<String, dynamic>>> getPublicChatBlockedUsers() async {
    try {
      final response = await ApiClient.instance.get<List<dynamic>>(
        '/chat/public/moderation',
      );
      return response.data!
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } catch (e) {
      debugPrint('AdminService.getPublicChatBlockedUsers error: $e');
      return [];
    }
  }

  // ==================== مدیریت چت‌های خصوصی ====================

  /// دریافت تمام مکالمات خصوصی
  Future<List<Map<String, dynamic>>> getAllPrivateConversations({
    int limit = 50,
    int offset = 0,
  }) async {
    return _adminRows('/admin/conversations', {
      'limit': limit,
      'offset': offset,
    });
  }

  /// دریافت پیام‌های یک مکالمه
  Future<List<Map<String, dynamic>>> getConversationMessages(
    String conversationId,
  ) async {
    return _adminRows('/admin/conversations/$conversationId/messages', {
      'limit': 200,
    });
  }

  /// حذف یک مکالمه خصوصی
  Future<bool> deletePrivateConversation(String conversationId) async {
    await ApiClient.instance.delete<dynamic>(
      '/admin/conversations/$conversationId',
    );
    return true;
  }

  /// ارسال هشدار به یک مکالمه خصوصی
  Future<bool> sendWarningToConversation(
    String conversationId,
    String warningMessage,
  ) async {
    final result = await FinanceApi.command(
      '/admin/conversations/$conversationId/warn',
      {'message': warningMessage},
    );
    return result['success'] == true;
  }

  // ==================== مدیریت چت عمومی ====================

  /// دریافت تمام پیام‌های چت عمومی
  Future<List<Map<String, dynamic>>> getAllPublicChatMessages({
    int limit = 50,
    int offset = 0,
    bool includeDeleted = false,
  }) async {
    try {
      final response = await ApiClient.instance.get<Map<String, dynamic>>(
        '/chat/public/messages',
        queryParameters: {
          'limit': limit,
          'offset': offset,
          'include_deleted': includeDeleted,
        },
      );
      return (response.data!['items'] as List).reversed
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    } catch (e) {
      debugPrint('AdminService.getAllPublicChatMessages error: $e');
      return [];
    }
  }

  /// حذف پیام از چت عمومی
  Future<bool> deletePublicChatMessage(String messageId) async {
    try {
      await ApiClient.instance.delete<dynamic>('/chat/messages/$messageId');
      return true;
    } catch (e) {
      debugPrint('AdminService.deletePublicChatMessage error: $e');
      return false;
    }
  }

  /// بازیابی پیام حذف شده از چت عمومی
  Future<bool> restorePublicChatMessage(String messageId) async {
    try {
      await ApiClient.instance.patch<dynamic>(
        '/chat/messages/$messageId',
        data: {'is_deleted': false},
      );
      return true;
    } catch (e) {
      debugPrint('AdminService.restorePublicChatMessage error: $e');
      return false;
    }
  }

  // ==================== مدیریت عکس‌ها و فایل‌ها ====================

  /// دریافت لیست تمام عکس‌های آپلود شده
  Future<List<Map<String, dynamic>>> getAllUploadedImages({
    int limit = 50,
    int offset = 0,
  }) async {
    final rows = await _adminRows('/admin/media', {
      'limit': limit,
      'offset': offset,
    });
    return rows
        .map(
          (r) => {
            ...r,
            'url': _backend.storage
                .from(r['bucket'] as String)
                .getPublicUrl(r['path'] as String),
          },
        )
        .toList();
  }

  // ==================== آمار و گزارشات ====================

  /// دریافت آمار کلی سیستم
  Future<Map<String, dynamic>> getSystemStats() async {
    return FinanceApi.get('/admin/overview');
  }

  // ==================== مدیریت برنامه‌های تمرینی و رژیمی ====================

  /// دریافت تمام برنامه‌های تمرینی
  Future<List<Map<String, dynamic>>> getAllWorkoutPrograms({
    int limit = 50,
    int offset = 0,
  }) async {
    return _adminRows('/admin/workout-programs', {
      'limit': limit,
      'offset': offset,
    });
  }

  /// دریافت تمام برنامه‌های رژیمی
  Future<List<Map<String, dynamic>>> getAllMealPlans({
    int limit = 50,
    int offset = 0,
  }) async {
    return _adminRows('/admin/meal-plans', {'limit': limit, 'offset': offset});
  }

  /// حذف برنامه تمرینی
  Future<bool> deleteWorkoutProgram(String programId) async {
    await ApiClient.instance.delete<dynamic>(
      '/admin/workout-programs/$programId',
    );
    return true;
  }

  /// حذف برنامه رژیمی
  Future<bool> deleteMealPlan(String mealPlanId) async {
    await ApiClient.instance.delete<dynamic>('/admin/meal-plans/$mealPlanId');
    return true;
  }

  // ==================== مدیریت روابط مربی-شاگرد ====================

  /// دریافت تمام روابط مربی-شاگرد
  Future<List<Map<String, dynamic>>> getAllTrainerClients({
    String? statusFilter,
    int limit = 50,
    int offset = 0,
  }) async {
    return _adminRows('/admin/trainer-relations', {
      'limit': limit,
      'offset': offset,
      if (statusFilter != null && statusFilter.isNotEmpty)
        'status': statusFilter,
    });
  }

  /// تغییر وضعیت رابطه مربی-شاگرد
  Future<bool> updateTrainerClientStatus(
    String relationshipId,
    String newStatus,
  ) async {
    await ApiClient.instance.patch<dynamic>(
      '/admin/trainer-relations/$relationshipId',
      data: {'status': newStatus},
    );
    return true;
  }

  /// حذف رابطه مربی-شاگرد
  Future<bool> deleteTrainerClient(String relationshipId) async {
    return updateTrainerClientStatus(relationshipId, 'ended');
  }

  // ==================== مدیریت پرداخت‌ها ====================

  /// دریافت تمام تراکنش‌های پرداخت
  Future<List<Map<String, dynamic>>> getAllPaymentTransactions({
    String? statusFilter,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      var query = _backend.from('payment_transactions').select();

      if (statusFilter != null && statusFilter.isNotEmpty) {
        query = query.eq('status', statusFilter);
      }

      final transactions = List<Map<String, dynamic>>.from(
        await query
                .order('created_at', ascending: false)
                .range(offset, offset + limit - 1)
            as List,
      );

      final profilesById = await _fetchProfilesByIds(
        transactions.map((transaction) => transaction['user_id'] as String?),
      );

      return _attachProfileFields(
        transactions,
        profilesById: profilesById,
        idField: 'user_id',
        profileField: 'user',
      );
    } catch (e) {
      debugPrint('AdminService.getAllPaymentTransactions error: $e');
      rethrow;
    }
  }

  /// بازپرداخت تراکنش (با دلیل واقعی ادمین و فرمان idempotent)
  Future<bool> refundTransaction(
    String transactionId, {
    String? reason,
  }) async {
    final cleanReason = (reason ?? '').trim().isNotEmpty
        ? reason!.trim()
        : 'بازپرداخت توسط مدیر';
    final result = await FinanceApi.command('orders/$transactionId/refund', {
      'reason': cleanReason,
    });
    return result['success'] == true;
  }

  // ==================== مدیریت کیف پول ====================

  /// دریافت تمام کیف پول‌ها
  Future<List<Map<String, dynamic>>> getAllWallets({
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final wallets = List<Map<String, dynamic>>.from(
        await _backend
                .from('wallets')
                .select()
                .order('balance', ascending: false)
                .range(offset, offset + limit - 1)
            as List,
      );

      final profilesById = await _fetchProfilesByIds(
        wallets.map((wallet) => wallet['user_id'] as String?),
      );

      return _attachProfileFields(
        wallets,
        profilesById: profilesById,
        idField: 'user_id',
        profileField: 'user',
      );
    } catch (e) {
      debugPrint('AdminService.getAllWallets error: $e');
      rethrow;
    }
  }

  /// شارژ دستی کیف پول (مبلغ به ریال)
  Future<bool> chargeWalletManually(
    String userId,
    int amountRial,
    String description,
  ) async {
    final result = await FinanceApi.command('wallet/$userId/adjust', {
      'mode': 'credit',
      'amountRial': amountRial,
      'amount': amountRial,
      'reason': description,
    });
    return result['success'] == true;
  }

  /// اصلاح مستقیم موجودی کیف پول (مبلغ به ریال)
  Future<bool> updateWalletBalanceDirectly(
    String userId,
    int newBalanceRial,
    String description,
  ) async {
    final result = await FinanceApi.command('wallet/$userId/adjust', {
      'mode': 'set',
      'amountRial': newBalanceRial,
      'amount': newBalanceRial,
      'reason': description,
    });
    return result['success'] == true;
  }

  /// دریافت تاریخچه تراکنش‌های کیف پول
  Future<List<Map<String, dynamic>>> getWalletTransactions(
    String walletId, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final response = await _backend
          .from('wallet_transactions')
          .select()
          .eq('wallet_id', walletId)
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return response.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('AdminService.getWalletTransactions error: $e');
      return [];
    }
  }

  // ==================== تاریخچه عملیات ادمین روی کیف پول ====================

  /// دریافت تاریخچه تمام عملیات ادمین روی کیف پول‌ها
  Future<List<Map<String, dynamic>>> getAdminWalletActions({
    String? adminId,
    String? targetUserId,
    String? actionType,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      // بدون join - اطلاعات کاربران را جداگانه می‌گیریم
      var query = _backend.from('admin_wallet_actions').select();

      if (adminId != null && adminId.isNotEmpty) {
        query = query.eq('admin_id', adminId);
      }

      if (targetUserId != null && targetUserId.isNotEmpty) {
        query = query.eq('target_user_id', targetUserId);
      }

      if (actionType != null && actionType.isNotEmpty) {
        query = query.eq('action_type', actionType);
      }

      final response = List<Map<String, dynamic>>.from(
        await query
                .order('created_at', ascending: false)
                .range(offset, offset + limit - 1)
            as List,
      );

      final profilesById = await _fetchProfilesByIds(
        response.expand(
          (action) => [
            action['admin_id'] as String?,
            action['target_user_id'] as String?,
          ],
        ),
        columns: 'id, username, first_name, last_name, avatar_url',
      );

      return _attachAdminAndTargetProfiles(response, profilesById);
    } catch (e) {
      debugPrint('AdminService.getAdminWalletActions error: $e');
      rethrow;
    }
  }

  // ==================== مدیریت کدهای تخفیف ====================

  /// دریافت تمام کدهای تخفیف
  Future<List<Map<String, dynamic>>> getAllDiscountCodes({
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final response = await _backend
          .from('discount_codes')
          .select()
          .order('created_at', ascending: false)
          .range(offset, offset + limit - 1);

      return response.cast<Map<String, dynamic>>();
    } catch (e) {
      debugPrint('AdminService.getAllDiscountCodes error: $e');
      rethrow;
    }
  }

  /// ایجاد کد تخفیف جدید
  Future<bool> createDiscountCode(Map<String, dynamic> codeData) async {
    try {
      final adminUser = _backend.auth.currentUser;
      if (adminUser == null) return false;

      await _backend.from('discount_codes').insert({
        ...codeData,
        'created_by': adminUser.id,
      });

      return true;
    } catch (e) {
      debugPrint('AdminService.createDiscountCode error: $e');
      return false;
    }
  }

  /// به‌روزرسانی کد تخفیف
  Future<bool> updateDiscountCode(
    String codeId,
    Map<String, dynamic> updates,
  ) async {
    try {
      await _backend.from('discount_codes').update(updates).eq('id', codeId);

      return true;
    } catch (e) {
      debugPrint('AdminService.updateDiscountCode error: $e');
      return false;
    }
  }

  /// حذف کد تخفیف
  Future<bool> deleteDiscountCode(String codeId) async {
    try {
      await _backend.from('discount_codes').delete().eq('id', codeId);
      return true;
    } catch (e) {
      debugPrint('AdminService.deleteDiscountCode error: $e');
      return false;
    }
  }

  // ==================== مدیریت اشتراک‌ها ====================

  /// دریافت تمام اشتراک‌ها
  Future<List<Map<String, dynamic>>> getAllSubscriptions({
    String? statusFilter,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      var query = _backend.from('subscriptions').select();

      if (statusFilter != null && statusFilter.isNotEmpty) {
        query = query.eq('status', statusFilter);
      }

      final subscriptions = List<Map<String, dynamic>>.from(
        await query
                .order('created_at', ascending: false)
                .range(offset, offset + limit - 1)
            as List,
      );

      final profilesById = await _fetchProfilesByIds(
        subscriptions.map((subscription) => subscription['user_id'] as String?),
      );

      return _attachProfileFields(
        subscriptions,
        profilesById: profilesById,
        idField: 'user_id',
        profileField: 'user',
      );
    } catch (e) {
      debugPrint('AdminService.getAllSubscriptions error: $e');
      return [];
    }
  }

  /// تمدید اشتراک
  Future<bool> extendSubscription(
    String subscriptionId,
    int additionalDays,
  ) async {
    await FinanceApi.post('subscriptions/$subscriptionId/action', {
      'action': 'extend',
      'days': additionalDays,
      'reason': 'Admin extension',
    });
    return true;
  }

  /// لغو اشتراک
  Future<bool> cancelSubscription(String subscriptionId) async {
    await FinanceApi.post('subscriptions/$subscriptionId/action', {
      'action': 'cancel',
      'reason': 'Admin cancellation',
    });
    return true;
  }

  // ==================== ارسال نوتیفیکیشن دسته‌ای ====================

  /// ارسال نوتیفیکیشن به تمام کاربران
  Future<bool> sendBroadcastNotification({
    required String title,
    required String body,
    String? targetRole,
    Map<String, dynamic>? data,
  }) async {
    final result = await FinanceApi.command('/admin/broadcasts', {
      'target_type': targetRole == null ? 'all' : 'role',
      if (targetRole != null) 'target_role': targetRole,
      'title': title,
      'body': body,
      if (data != null) 'data': data,
    });
    return result['success'] == true;
  }

  // ==================== گزارش‌های مالی ====================

  /// دریافت گزارش مالی
  Future<Map<String, dynamic>> getFinancialReport({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    return FinanceApi.get(
      '/admin/finance/report',
      query: {
        if (startDate != null) 'start_date': startDate.toIso8601String(),
        if (endDate != null) 'end_date': endDate.toIso8601String(),
      },
    );
  }

  // ==================== مدیریت مدارک مربیان ====================

  /// دریافت تمام مدارک (با فیلتر وضعیت)
  Future<List<Map<String, dynamic>>> getAllCertificates({
    String? statusFilter,
    String? typeFilter,
    String? trainerIdFilter,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      var query = _backend.from('certificates').select();

      if (statusFilter != null && statusFilter.isNotEmpty) {
        query = query.eq('status', statusFilter);
      }
      if (typeFilter != null && typeFilter.isNotEmpty) {
        query = query.eq('type', typeFilter);
      }
      if (trainerIdFilter != null && trainerIdFilter.isNotEmpty) {
        query = query.eq('trainer_id', trainerIdFilter);
      }

      final response = List<Map<String, dynamic>>.from(
        await query
                .order('created_at', ascending: false)
                .range(offset, offset + limit - 1)
            as List,
      );

      final profilesById = await _fetchProfilesByIds(
        response.map((cert) => cert['trainer_id'] as String?),
        columns: 'id, username, first_name, last_name, avatar_url',
      );

      return _attachProfileFields(
        response,
        profilesById: profilesById,
        idField: 'trainer_id',
        profileField: 'trainer',
      );
    } catch (e) {
      debugPrint('AdminService.getAllCertificates error: $e');
      rethrow;
    }
  }

  /// دریافت آمار مدارک (تجمیعی در یک کوئری به جای ۴ اسکن کامل)
  Future<Map<String, dynamic>> getCertificateStats() async {
    try {
      final rows = await _backend.from('certificates').select('status');
      var pendingCount = 0;
      var approvedCount = 0;
      var rejectedCount = 0;
      for (final r in rows) {
        final st = (r['status'] as String?) ?? 'pending';
        if (st == 'approved') {
          approvedCount++;
        } else if (st == 'rejected') {
          rejectedCount++;
        } else {
          pendingCount++;
        }
      }
      return {
        'total': rows.length,
        'pending': pendingCount,
        'approved': approvedCount,
        'rejected': rejectedCount,
      };
    } catch (e) {
      debugPrint('AdminService.getCertificateStats error: $e');
      return {'total': 0, 'pending': 0, 'approved': 0, 'rejected': 0};
    }
  }

  /// تایید مدرک
  Future<bool> approveCertificate(String certificateId) async {
    try {
      final adminUser = _backend.auth.currentUser;
      if (adminUser == null) return false;

      await _backend
          .from('certificates')
          .update({
            'status': 'approved',
            'approved_by': adminUser.id,
            'approved_at': DateTime.now().toIso8601String(),
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', certificateId);

      return true;
    } catch (e) {
      debugPrint('AdminService.approveCertificate error: $e');
      return false;
    }
  }

  /// رد مدرک
  Future<bool> rejectCertificate(
    String certificateId,
    String rejectionReason,
  ) async {
    try {
      final adminUser = _backend.auth.currentUser;
      if (adminUser == null) return false;

      await _backend
          .from('certificates')
          .update({
            'status': 'rejected',
            'rejection_reason': rejectionReason,
            'approved_by': null,
            'approved_at': null,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', certificateId);

      return true;
    } catch (e) {
      debugPrint('AdminService.rejectCertificate error: $e');
      return false;
    }
  }

  /// حذف مدرک
  Future<bool> deleteCertificate(String certificateId) async {
    try {
      await _backend.from('certificates').delete().eq('id', certificateId);
      return true;
    } catch (e) {
      debugPrint('AdminService.deleteCertificate error: $e');
      return false;
    }
  }
}
