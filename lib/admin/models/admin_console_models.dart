Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value.map(_asMap).toList();
}

int _asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double? _asDouble(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

DateTime? _asDate(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

class AdminActorBrief {
  const AdminActorBrief({
    required this.id,
    required this.displayName,
    this.username,
    this.avatarUrl,
    this.role,
  });

  factory AdminActorBrief.fromJson(Map<String, dynamic> json) {
    final full = (json['full_name'] as String?)?.trim() ?? '';
    final first = (json['first_name'] as String?)?.trim() ?? '';
    final last = (json['last_name'] as String?)?.trim() ?? '';
    final combined = '$first $last'.trim();
    final username = (json['username'] as String?)?.trim();
    final display = full.isNotEmpty
        ? full
        : (combined.isNotEmpty
            ? combined
            : (username != null && username.isNotEmpty ? username : 'کاربر'));
    return AdminActorBrief(
      id: (json['id'] as String?) ?? '',
      displayName: display,
      username: username,
      avatarUrl: json['avatar_url'] as String?,
      role: json['role'] as String?,
    );
  }

  final String id;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final String? role;
}

class AdminKpis {
  const AdminKpis({
    this.totalUsers = 0,
    this.trainersCount = 0,
    this.athletesCount = 0,
    this.bannedUsersCount = 0,
    this.newUsers7d = 0,
    this.pendingPayoutsCount = 0,
    this.pendingPayoutsRial = 0,
    this.pendingCertificatesCount = 0,
    this.pendingCustomExercisesCount = 0,
    this.frozenEscrowsCount = 0,
    this.frozenEscrowsRial = 0,
    this.crashes24hCount = 0,
    this.openCrashesTotal = 0,
    this.activeSubscriptionsCount = 0,
    this.monthlyRevenueRial = 0,
    this.totalRevenueRial = 0,
  });

  factory AdminKpis.fromJson(Map<String, dynamic> json) {
    return AdminKpis(
      totalUsers: _asInt(json['total_users']),
      trainersCount: _asInt(json['trainers_count']),
      athletesCount: _asInt(json['athletes_count']),
      bannedUsersCount: _asInt(json['banned_users_count']),
      newUsers7d: _asInt(json['new_users_7d']),
      pendingPayoutsCount: _asInt(json['pending_payouts_count']),
      pendingPayoutsRial: _asInt(json['pending_payouts_rial']),
      pendingCertificatesCount: _asInt(json['pending_certificates_count']),
      pendingCustomExercisesCount: _asInt(json['pending_custom_exercises_count']),
      frozenEscrowsCount: _asInt(json['frozen_escrows_count']),
      frozenEscrowsRial: _asInt(json['frozen_escrows_rial']),
      crashes24hCount: _asInt(json['crashes_24h_count']),
      openCrashesTotal: _asInt(json['open_crashes_total']),
      activeSubscriptionsCount: _asInt(json['active_subscriptions_count']),
      monthlyRevenueRial: _asInt(json['monthly_revenue_rial']),
      totalRevenueRial: _asInt(json['total_revenue_rial']),
    );
  }

  final int totalUsers;
  final int trainersCount;
  final int athletesCount;
  final int bannedUsersCount;
  final int newUsers7d;
  final int pendingPayoutsCount;
  final int pendingPayoutsRial;
  final int pendingCertificatesCount;
  final int pendingCustomExercisesCount;
  final int frozenEscrowsCount;
  final int frozenEscrowsRial;
  final int crashes24hCount;
  final int openCrashesTotal;
  final int activeSubscriptionsCount;
  final int monthlyRevenueRial;
  final int totalRevenueRial;

  int get totalPendingApprovals =>
      pendingCertificatesCount + pendingCustomExercisesCount;
  int get totalUrgentOps =>
      pendingPayoutsCount +
      pendingCertificatesCount +
      pendingCustomExercisesCount +
      frozenEscrowsCount;
}

class AdminBadges {
  const AdminBadges({
    this.approvals = 0,
    this.finops = 0,
    this.system = 0,
  });

  factory AdminBadges.fromJson(Map<String, dynamic> json) {
    return AdminBadges(
      approvals: _asInt(json['approvals']),
      finops: _asInt(json['finops']),
      system: _asInt(json['system']),
    );
  }

  final int approvals;
  final int finops;
  final int system;

  int get total => approvals + finops + system;
}

class AdminUrgentItem {
  const AdminUrgentItem({
    required this.id,
    required this.type,
    required this.severity,
    required this.title,
    required this.subtitle,
    required this.targetSection,
    this.amountRial,
    this.createdAt,
  });

  factory AdminUrgentItem.fromJson(Map<String, dynamic> json) {
    return AdminUrgentItem(
      id: (json['id'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      severity: (json['severity'] as String?) ?? 'info',
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      targetSection: (json['target_section'] as String?) ?? 'overview',
      amountRial: json['amount_rial'] != null ? _asInt(json['amount_rial']) : null,
      createdAt: _asDate(json['created_at']),
    );
  }

  final String id;
  final String type;
  final String severity;
  final String title;
  final String subtitle;
  final String targetSection;
  final int? amountRial;
  final DateTime? createdAt;
}

class AdminSystemHealth {
  const AdminSystemHealth({
    this.databaseOk = true,
    this.databaseLatencyMs = 0,
    this.uptimeSeconds = 0,
    this.heapUsedMb = 0,
    this.rssMb = 0,
    this.nodeVersion = '',
    this.timestamp,
  });

  factory AdminSystemHealth.fromJson(Map<String, dynamic> json) {
    return AdminSystemHealth(
      databaseOk: json['database_ok'] != false,
      databaseLatencyMs: _asInt(json['database_latency_ms']),
      uptimeSeconds: _asInt(json['uptime_seconds']),
      heapUsedMb: _asInt(json['heap_used_mb']),
      rssMb: _asInt(json['rss_mb']),
      nodeVersion: (json['node_version'] as String?) ?? '',
      timestamp: _asDate(json['timestamp']),
    );
  }

  final bool databaseOk;
  final int databaseLatencyMs;
  final int uptimeSeconds;
  final int heapUsedMb;
  final int rssMb;
  final String nodeVersion;
  final DateTime? timestamp;
}

class AdminAuditEntry {
  const AdminAuditEntry({
    required this.id,
    required this.source,
    required this.module,
    required this.action,
    required this.severity,
    required this.actorName,
    required this.summary,
    this.actorId,
    this.targetType,
    this.targetId,
    this.reason,
    this.beforeState,
    this.afterState,
    this.createdAt,
  });

  factory AdminAuditEntry.fromJson(Map<String, dynamic> json) {
    final before = json['before_state'];
    final after = json['after_state'];
    return AdminAuditEntry(
      id: (json['id'] as String?) ?? '',
      source: (json['source'] as String?) ?? 'admin_audit',
      module: (json['module'] as String?) ?? 'system',
      action: (json['action'] as String?) ?? '',
      severity: (json['severity'] as String?) ?? 'info',
      actorId: json['actor_id'] as String?,
      actorName: (json['actor_name'] as String?) ?? 'ادمین',
      targetType: json['target_type'] as String?,
      targetId: json['target_id'] as String?,
      summary: (json['summary'] as String?) ?? '',
      reason: json['reason'] as String?,
      beforeState: before is Map ? _asMap(before) : null,
      afterState: after is Map ? _asMap(after) : null,
      createdAt: _asDate(json['created_at']),
    );
  }

  final String id;
  final String source;
  final String module;
  final String action;
  final String severity;
  final String? actorId;
  final String actorName;
  final String? targetType;
  final String? targetId;
  final String summary;
  final String? reason;
  final Map<String, dynamic>? beforeState;
  final Map<String, dynamic>? afterState;
  final DateTime? createdAt;
}

class AdminCommandSummary {
  const AdminCommandSummary({
    required this.kpis,
    required this.badges,
    required this.urgentQueue,
    required this.recentAudits,
    required this.systemHealth,
  });

  factory AdminCommandSummary.fromJson(Map<String, dynamic> json) {
    return AdminCommandSummary(
      kpis: AdminKpis.fromJson(_asMap(json['kpis'])),
      badges: AdminBadges.fromJson(_asMap(json['badges'])),
      urgentQueue: _asMapList(json['urgent_queue'])
          .map(AdminUrgentItem.fromJson)
          .toList(),
      recentAudits: _asMapList(json['recent_audits'])
          .map(AdminAuditEntry.fromJson)
          .toList(),
      systemHealth: AdminSystemHealth.fromJson(_asMap(json['system_health'])),
    );
  }

  final AdminKpis kpis;
  final AdminBadges badges;
  final List<AdminUrgentItem> urgentQueue;
  final List<AdminAuditEntry> recentAudits;
  final AdminSystemHealth systemHealth;
}

class AdminUser360Detail {
  const AdminUser360Detail({
    required this.id,
    required this.displayName,
    required this.role,
    required this.isActive,
    required this.isBanned,
    required this.isSystem,
    required this.subscriptions,
    required this.orders,
    required this.trainerPurchases,
    required this.audits,
    this.phone,
    this.username,
    this.avatarUrl,
    this.bio,
    this.height,
    this.weight,
    this.league,
    this.streakDays = 0,
    this.points = 0,
    this.createdAt,
    this.walletBalanceRial,
    this.walletFrozen = false,
    this.trainerBalanceRial,
    this.trainerVerified = false,
    this.trainerScore = 0,
    this.trainerActiveClients = 0,
    this.relationsCount = 0,
  });

  factory AdminUser360Detail.fromJson(Map<String, dynamic> json) {
    final u = _asMap(json['user']);
    final w = json['wallet'] is Map ? _asMap(json['wallet']) : null;
    final tf = json['trainer_finance'] is Map ? _asMap(json['trainer_finance']) : null;
    final td = json['trainer_detail'] is Map ? _asMap(json['trainer_detail']) : null;
    return AdminUser360Detail(
      id: (u['id'] as String?) ?? '',
      displayName: (u['display_name'] as String?) ?? 'کاربر',
      phone: u['phone'] as String?,
      username: u['username'] as String?,
      avatarUrl: u['avatar_url'] as String?,
      role: (u['role'] as String?) ?? 'athlete',
      isActive: u['is_active'] != false,
      isBanned: u['is_banned'] == true,
      isSystem: u['is_system'] == true,
      bio: u['bio'] as String?,
      height: _asDouble(u['height']),
      weight: _asDouble(u['weight']),
      league: u['league'] as String?,
      streakDays: _asInt(u['streak_days']),
      points: _asInt(u['points']),
      createdAt: _asDate(u['created_at']),
      walletBalanceRial: w != null ? _asInt(w['balance_rial']) : null,
      walletFrozen: w?['is_frozen'] == true,
      trainerBalanceRial: tf != null ? _asInt(tf['balance_rial']) : null,
      trainerVerified: td?['is_verified'] == true,
      trainerScore: _asDouble(td?['score']) ?? 0,
      trainerActiveClients: _asInt(td?['active_clients_count']),
      relationsCount: _asInt(json['relations_count']),
      subscriptions: _asMapList(json['subscriptions']),
      orders: _asMapList(json['orders']),
      trainerPurchases: _asMapList(json['trainer_purchases']),
      audits: _asMapList(json['audits']).map(AdminAuditEntry.fromJson).toList(),
    );
  }

  final String id;
  final String displayName;
  final String? phone;
  final String? username;
  final String? avatarUrl;
  final String role;
  final bool isActive;
  final bool isBanned;
  final bool isSystem;
  final String? bio;
  final double? height;
  final double? weight;
  final String? league;
  final int streakDays;
  final int points;
  final DateTime? createdAt;
  final int? walletBalanceRial;
  final bool walletFrozen;
  final int? trainerBalanceRial;
  final bool trainerVerified;
  final double trainerScore;
  final int trainerActiveClients;
  final int relationsCount;
  final List<Map<String, dynamic>> subscriptions;
  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> trainerPurchases;
  final List<AdminAuditEntry> audits;
}

class AdminCustomExerciseItem {
  const AdminCustomExerciseItem({
    required this.id,
    required this.trainer,
    required this.name,
    required this.mainMuscle,
    required this.difficulty,
    required this.equipment,
    required this.description,
    required this.isPublic,
    required this.approved,
    required this.reviewStatus,
    this.imageUrl,
    this.videoUrl,
    this.rejectionReason,
    this.updatedAt,
  });

  factory AdminCustomExerciseItem.fromJson(Map<String, dynamic> json) {
    return AdminCustomExerciseItem(
      id: (json['id'] as String?) ?? '',
      trainer: AdminActorBrief.fromJson(_asMap(json['trainer'])),
      name: (json['name'] as String?) ?? 'بدون نام',
      mainMuscle: (json['main_muscle'] as String?) ?? '',
      difficulty: (json['difficulty'] as String?) ?? '',
      equipment: (json['equipment'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      imageUrl: json['image_url'] as String?,
      videoUrl: json['video_url'] as String?,
      isPublic: json['is_public'] == true,
      approved: json['approved'] == true,
      reviewStatus: (json['review_status'] as String?) ?? 'pending',
      rejectionReason: json['rejection_reason'] as String?,
      updatedAt: _asDate(json['updated_at']),
    );
  }

  final String id;
  final AdminActorBrief trainer;
  final String name;
  final String mainMuscle;
  final String difficulty;
  final String equipment;
  final String description;
  final String? imageUrl;
  final String? videoUrl;
  final bool isPublic;
  final bool approved;
  final String reviewStatus;
  final String? rejectionReason;
  final DateTime? updatedAt;
}

class AdminCustomExercisesResponse {
  const AdminCustomExercisesResponse({
    required this.counts,
    required this.items,
  });

  factory AdminCustomExercisesResponse.fromJson(Map<String, dynamic> json) {
    final raw = _asMap(json['counts']);
    return AdminCustomExercisesResponse(
      counts: raw.map((k, v) => MapEntry(k, _asInt(v))),
      items: _asMapList(json['items'])
          .map(AdminCustomExerciseItem.fromJson)
          .toList(),
    );
  }

  final Map<String, int> counts;
  final List<AdminCustomExerciseItem> items;
}

class AdminChannelItem {
  const AdminChannelItem({
    required this.id,
    required this.trainer,
    required this.isEnabled,
    required this.postCount,
    this.updatedAt,
  });

  factory AdminChannelItem.fromJson(Map<String, dynamic> json) {
    return AdminChannelItem(
      id: (json['id'] as String?) ?? '',
      trainer: AdminActorBrief.fromJson(_asMap(json['trainer'])),
      isEnabled: json['is_enabled'] != false,
      postCount: _asInt(json['post_count']),
      updatedAt: _asDate(json['updated_at']),
    );
  }

  final String id;
  final AdminActorBrief trainer;
  final bool isEnabled;
  final int postCount;
  final DateTime? updatedAt;
}

class AdminChannelPostItem {
  const AdminChannelPostItem({
    required this.id,
    required this.trainer,
    required this.contentType,
    required this.textContent,
    this.mediaUrl,
    this.createdAt,
  });

  factory AdminChannelPostItem.fromJson(Map<String, dynamic> json) {
    return AdminChannelPostItem(
      id: (json['id'] as String?) ?? '',
      trainer: AdminActorBrief.fromJson(_asMap(json['trainer'])),
      contentType: (json['content_type'] as String?) ?? 'text',
      textContent: (json['text_content'] as String?) ?? '',
      mediaUrl: json['media_url'] as String?,
      createdAt: _asDate(json['created_at']),
    );
  }

  final String id;
  final AdminActorBrief trainer;
  final String contentType;
  final String textContent;
  final String? mediaUrl;
  final DateTime? createdAt;
}

class AdminChannelsResponse {
  const AdminChannelsResponse({
    required this.channels,
    required this.recentPosts,
  });

  factory AdminChannelsResponse.fromJson(Map<String, dynamic> json) {
    return AdminChannelsResponse(
      channels: _asMapList(json['channels']).map(AdminChannelItem.fromJson).toList(),
      recentPosts: _asMapList(json['recent_posts'])
          .map(AdminChannelPostItem.fromJson)
          .toList(),
    );
  }

  final List<AdminChannelItem> channels;
  final List<AdminChannelPostItem> recentPosts;
}

class AdminReviewItem {
  const AdminReviewItem({
    required this.id,
    required this.rating,
    required this.comment,
    required this.athlete,
    required this.trainer,
    this.createdAt,
  });

  factory AdminReviewItem.fromJson(Map<String, dynamic> json) {
    return AdminReviewItem(
      id: (json['id'] as String?) ?? '',
      rating: _asInt(json['rating'], 5),
      comment: (json['comment'] as String?) ?? '',
      athlete: AdminActorBrief.fromJson(_asMap(json['athlete'])),
      trainer: AdminActorBrief.fromJson(_asMap(json['trainer'])),
      createdAt: _asDate(json['created_at']),
    );
  }

  final String id;
  final int rating;
  final String comment;
  final AdminActorBrief athlete;
  final AdminActorBrief trainer;
  final DateTime? createdAt;
}

class AdminCrashReportItem {
  const AdminCrashReportItem({
    required this.id,
    required this.user,
    required this.errorType,
    required this.errorMessage,
    required this.stackTrace,
    required this.platform,
    required this.appVersion,
    required this.isFatal,
    required this.triageStatus,
    this.triageNotes,
    this.createdAt,
  });

  factory AdminCrashReportItem.fromJson(Map<String, dynamic> json) {
    return AdminCrashReportItem(
      id: (json['id'] as String?) ?? '',
      user: AdminActorBrief.fromJson(_asMap(json['user'])),
      errorType: (json['error_type'] as String?) ?? '',
      errorMessage: (json['error_message'] as String?) ?? '',
      stackTrace: (json['stack_trace'] as String?) ?? '',
      platform: (json['platform'] as String?) ?? '',
      appVersion: (json['app_version'] as String?) ?? '',
      isFatal: json['is_fatal'] == true,
      triageStatus: (json['triage_status'] as String?) ?? 'open',
      triageNotes: json['triage_notes'] as String?,
      createdAt: _asDate(json['created_at']),
    );
  }

  final String id;
  final AdminActorBrief user;
  final String errorType;
  final String errorMessage;
  final String stackTrace;
  final String platform;
  final String appVersion;
  final bool isFatal;
  final String triageStatus;
  final String? triageNotes;
  final DateTime? createdAt;
}

class AdminCrashesResponse {
  const AdminCrashesResponse({
    required this.counts,
    required this.items,
  });

  factory AdminCrashesResponse.fromJson(Map<String, dynamic> json) {
    final raw = _asMap(json['counts']);
    return AdminCrashesResponse(
      counts: raw.map((k, v) => MapEntry(k, _asInt(v))),
      items: _asMapList(json['items'])
          .map(AdminCrashReportItem.fromJson)
          .toList(),
    );
  }

  final Map<String, int> counts;
  final List<AdminCrashReportItem> items;
}
