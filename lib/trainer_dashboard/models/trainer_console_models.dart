Map<String, dynamic> _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value.map(_asMap).toList();
}

List<String> _asStringList(Object? value) {
  if (value is! List) return const <String>[];
  return value.map((e) => e.toString()).where((e) => e.isNotEmpty).toList();
}

int _asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}

double? _asDoubleOrNull(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

DateTime? _asDateOrNull(Object? value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  return DateTime.tryParse(value.toString());
}

class TrainerAthleteBrief {
  const TrainerAthleteBrief({
    required this.id,
    required this.displayName,
    this.username,
    this.avatarUrl,
    this.height,
    this.weight,
    this.fitnessGoal,
    this.streakDays = 0,
    this.league,
    this.lastActivityDate,
  });

  factory TrainerAthleteBrief.fromJson(Map<String, dynamic> json) {
    final fullName = (json['full_name'] as String?)?.trim() ?? '';
    final first = (json['first_name'] as String?)?.trim() ?? '';
    final last = (json['last_name'] as String?)?.trim() ?? '';
    final combined = '$first $last'.trim();
    final username = (json['username'] as String?)?.trim();
    final display = fullName.isNotEmpty
        ? fullName
        : (combined.isNotEmpty
            ? combined
            : (username != null && username.isNotEmpty ? username : 'شاگرد'));

    return TrainerAthleteBrief(
      id: (json['id'] as String?) ?? '',
      displayName: display,
      username: username,
      avatarUrl: json['avatar_url'] as String?,
      height: _asDoubleOrNull(json['height']),
      weight: _asDoubleOrNull(json['weight']),
      fitnessGoal: json['fitness_goal'] as String?,
      streakDays: _asInt(json['streak_days']),
      league: json['league'] as String?,
      lastActivityDate: _asDateOrNull(json['last_activity_date']),
    );
  }

  final String id;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final double? height;
  final double? weight;
  final String? fitnessGoal;
  final int streakDays;
  final String? league;
  final DateTime? lastActivityDate;
}

class TrainerIdentityBrief {
  const TrainerIdentityBrief({
    required this.id,
    required this.displayName,
    this.username,
    this.avatarUrl,
    this.isVerified = false,
    this.score = 0,
    this.reviewsCount = 0,
    this.experienceYears = 0,
    this.specializations = '',
  });

  factory TrainerIdentityBrief.fromJson(Map<String, dynamic> json) {
    return TrainerIdentityBrief(
      id: (json['id'] as String?) ?? '',
      displayName: (json['display_name'] as String?) ?? 'مربی',
      username: json['username'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      isVerified: json['is_verified'] == true,
      score: _asDoubleOrNull(json['score']) ?? 0,
      reviewsCount: _asInt(json['reviews_count']),
      experienceYears: _asInt(json['experience_years']),
      specializations: (json['specializations'] as String?) ?? '',
    );
  }

  final String id;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final bool isVerified;
  final double score;
  final int reviewsCount;
  final int experienceYears;
  final String specializations;
}

class TrainerKpis {
  const TrainerKpis({
    this.activeClients = 0,
    this.totalClients = 0,
    this.pendingClientRequests = 0,
    this.pendingProgramOrders = 0,
    this.delayedOrders = 0,
    this.pendingCheckIns = 0,
    this.expiringSubscriptionsSoon = 0,
    this.atRiskInactiveClients = 0,
    this.templateCount = 0,
    this.withdrawableRial = 0,
    this.pendingEscrowRial = 0,
    this.monthlyEarningsRial = 0,
    this.totalEarningsRial = 0,
  });

  factory TrainerKpis.fromJson(Map<String, dynamic> json) {
    return TrainerKpis(
      activeClients: _asInt(json['active_clients']),
      totalClients: _asInt(json['total_clients']),
      pendingClientRequests: _asInt(json['pending_client_requests']),
      pendingProgramOrders: _asInt(json['pending_program_orders']),
      delayedOrders: _asInt(json['delayed_orders']),
      pendingCheckIns: _asInt(json['pending_check_ins']),
      expiringSubscriptionsSoon: _asInt(json['expiring_subscriptions_soon']),
      atRiskInactiveClients: _asInt(json['at_risk_inactive_clients']),
      templateCount: _asInt(json['template_count']),
      withdrawableRial: _asInt(json['withdrawable_rial']),
      pendingEscrowRial: _asInt(json['pending_escrow_rial']),
      monthlyEarningsRial: _asInt(json['monthly_earnings_rial']),
      totalEarningsRial: _asInt(json['total_earnings_rial']),
    );
  }

  final int activeClients;
  final int totalClients;
  final int pendingClientRequests;
  final int pendingProgramOrders;
  final int delayedOrders;
  final int pendingCheckIns;
  final int expiringSubscriptionsSoon;
  final int atRiskInactiveClients;
  final int templateCount;
  final int withdrawableRial;
  final int pendingEscrowRial;
  final int monthlyEarningsRial;
  final int totalEarningsRial;

  int get totalActionNeeded =>
      pendingProgramOrders + pendingClientRequests + pendingCheckIns;
}

class TrainerOnboardingItem {
  const TrainerOnboardingItem({
    required this.key,
    required this.label,
    required this.done,
    required this.route,
  });

  factory TrainerOnboardingItem.fromJson(Map<String, dynamic> json) {
    return TrainerOnboardingItem(
      key: (json['key'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      done: json['done'] == true,
      route: (json['route'] as String?) ?? 'profile',
    );
  }

  final String key;
  final String label;
  final bool done;
  final String route;
}

class TrainerOnboardingInfo {
  const TrainerOnboardingInfo({
    required this.score,
    required this.completedSteps,
    required this.totalSteps,
    required this.items,
  });

  factory TrainerOnboardingInfo.fromJson(Map<String, dynamic> json) {
    return TrainerOnboardingInfo(
      score: _asInt(json['score']),
      completedSteps: _asInt(json['completed_steps']),
      totalSteps: _asInt(json['total_steps'], 5),
      items: _asMapList(json['items']).map(TrainerOnboardingItem.fromJson).toList(),
    );
  }

  final int score;
  final int completedSteps;
  final int totalSteps;
  final List<TrainerOnboardingItem> items;
}

class TrainerTriageItem {
  const TrainerTriageItem({
    required this.id,
    required this.type,
    required this.priority,
    required this.athlete,
    this.serviceType,
    this.programStatus,
    this.waitDays = 0,
    this.amountRial = 0,
    this.weightKg,
    this.adherenceScore,
    this.createdAt,
    this.expiryDate,
  });

  factory TrainerTriageItem.fromJson(Map<String, dynamic> json) {
    return TrainerTriageItem(
      id: (json['id'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      priority: (json['priority'] as String?) ?? 'medium',
      athlete: TrainerAthleteBrief.fromJson(_asMap(json['athlete'])),
      serviceType: json['service_type'] as String?,
      programStatus: json['program_status'] as String?,
      waitDays: _asInt(json['wait_days']),
      amountRial: _asInt(json['amount_rial']),
      weightKg: _asDoubleOrNull(json['weight_kg']),
      adherenceScore: json['adherence_score'] != null ? _asInt(json['adherence_score']) : null,
      createdAt: _asDateOrNull(json['created_at']),
      expiryDate: _asDateOrNull(json['expiry_date']),
    );
  }

  final String id;
  final String type;
  final String priority;
  final TrainerAthleteBrief athlete;
  final String? serviceType;
  final String? programStatus;
  final int waitDays;
  final int amountRial;
  final double? weightKg;
  final int? adherenceScore;
  final DateTime? createdAt;
  final DateTime? expiryDate;
}

class TrainerRetentionItem {
  const TrainerRetentionItem({
    required this.athlete,
    required this.reason,
    this.daysInactive,
    this.daysLeft,
    this.serviceType,
    this.streakDays = 0,
  });

  factory TrainerRetentionItem.fromJson(Map<String, dynamic> json) {
    return TrainerRetentionItem(
      athlete: TrainerAthleteBrief.fromJson(_asMap(json['athlete'])),
      reason: (json['reason'] as String?) ?? 'inactive',
      daysInactive: json['days_inactive'] != null ? _asInt(json['days_inactive']) : null,
      daysLeft: json['days_left'] != null ? _asInt(json['days_left']) : null,
      serviceType: json['service_type'] as String?,
      streakDays: _asInt(json['streak_days']),
    );
  }

  final TrainerAthleteBrief athlete;
  final String reason;
  final int? daysInactive;
  final int? daysLeft;
  final String? serviceType;
  final int streakDays;
}

class TrainerActivityEntry {
  const TrainerActivityEntry({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.amountRial,
    this.createdAt,
  });

  factory TrainerActivityEntry.fromJson(Map<String, dynamic> json) {
    return TrainerActivityEntry(
      id: (json['id'] as String?) ?? '',
      kind: (json['kind'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      amountRial: json['amount_rial'] != null ? _asInt(json['amount_rial']) : null,
      createdAt: _asDateOrNull(json['created_at']),
    );
  }

  final String id;
  final String kind;
  final String title;
  final String subtitle;
  final int? amountRial;
  final DateTime? createdAt;
}

class TrainerDashboardSummary {
  const TrainerDashboardSummary({
    required this.trainer,
    required this.kpis,
    required this.onboarding,
    required this.triageQueue,
    required this.retentionRadar,
    required this.recentActivity,
  });

  factory TrainerDashboardSummary.fromJson(Map<String, dynamic> json) {
    return TrainerDashboardSummary(
      trainer: TrainerIdentityBrief.fromJson(_asMap(json['trainer'])),
      kpis: TrainerKpis.fromJson(_asMap(json['kpis'])),
      onboarding: TrainerOnboardingInfo.fromJson(_asMap(json['onboarding'])),
      triageQueue: _asMapList(json['triage_queue']).map(TrainerTriageItem.fromJson).toList(),
      retentionRadar: _asMapList(json['retention_radar']).map(TrainerRetentionItem.fromJson).toList(),
      recentActivity: _asMapList(json['recent_activity']).map(TrainerActivityEntry.fromJson).toList(),
    );
  }

  final TrainerIdentityBrief trainer;
  final TrainerKpis kpis;
  final TrainerOnboardingInfo onboarding;
  final List<TrainerTriageItem> triageQueue;
  final List<TrainerRetentionItem> retentionRadar;
  final List<TrainerActivityEntry> recentActivity;
}

class TrainerClientTelemetry {
  const TrainerClientTelemetry({
    this.workoutDays7d = 0,
    this.foodDays7d = 0,
    this.adherence7dPct = 0,
    this.daysInactive,
    this.pendingCheckIns = 0,
    this.needsAttention = false,
    this.isExpiringSoon = false,
  });

  factory TrainerClientTelemetry.fromJson(Map<String, dynamic> json) {
    return TrainerClientTelemetry(
      workoutDays7d: _asInt(json['workout_days_7d']),
      foodDays7d: _asInt(json['food_days_7d']),
      adherence7dPct: _asInt(json['adherence_7d_pct']),
      daysInactive: json['days_inactive'] != null ? _asInt(json['days_inactive']) : null,
      pendingCheckIns: _asInt(json['pending_check_ins']),
      needsAttention: json['needs_attention'] == true,
      isExpiringSoon: json['is_expiring_soon'] == true,
    );
  }

  final int workoutDays7d;
  final int foodDays7d;
  final int adherence7dPct;
  final int? daysInactive;
  final int pendingCheckIns;
  final bool needsAttention;
  final bool isExpiringSoon;
}

class TrainerActiveSubBrief {
  const TrainerActiveSubBrief({
    required this.id,
    required this.serviceType,
    required this.programStatus,
    this.expiryDate,
    this.daysLeft,
  });

  factory TrainerActiveSubBrief.fromJson(Map<String, dynamic> json) {
    return TrainerActiveSubBrief(
      id: (json['id'] as String?) ?? '',
      serviceType: (json['service_type'] as String?) ?? '',
      programStatus: (json['program_status'] as String?) ?? '',
      expiryDate: _asDateOrNull(json['expiry_date']),
      daysLeft: json['days_left'] != null ? _asInt(json['days_left']) : null,
    );
  }

  final String id;
  final String serviceType;
  final String programStatus;
  final DateTime? expiryDate;
  final int? daysLeft;
}

class TrainerClientRosterItem {
  const TrainerClientRosterItem({
    required this.relationId,
    required this.status,
    required this.athlete,
    required this.telemetry,
    this.startDate,
    this.endDate,
    this.activeSubscription,
    this.pinnedNoteContent,
    this.pinnedNoteCategory,
  });

  factory TrainerClientRosterItem.fromJson(Map<String, dynamic> json) {
    final subMap = json['active_subscription'];
    final noteMap = json['pinned_note'];
    return TrainerClientRosterItem(
      relationId: (json['relation_id'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'active',
      athlete: TrainerAthleteBrief.fromJson(_asMap(json['athlete'])),
      telemetry: TrainerClientTelemetry.fromJson(_asMap(json['telemetry'])),
      startDate: _asDateOrNull(json['start_date']),
      endDate: _asDateOrNull(json['end_date']),
      activeSubscription: subMap is Map ? TrainerActiveSubBrief.fromJson(_asMap(subMap)) : null,
      pinnedNoteContent: noteMap is Map ? _asMap(noteMap)['content'] as String? : null,
      pinnedNoteCategory: noteMap is Map ? _asMap(noteMap)['category'] as String? : null,
    );
  }

  final String relationId;
  final String status;
  final TrainerAthleteBrief athlete;
  final TrainerClientTelemetry telemetry;
  final DateTime? startDate;
  final DateTime? endDate;
  final TrainerActiveSubBrief? activeSubscription;
  final String? pinnedNoteContent;
  final String? pinnedNoteCategory;
}

class TrainerClientRosterResponse {
  const TrainerClientRosterResponse({
    required this.counts,
    required this.items,
  });

  factory TrainerClientRosterResponse.fromJson(Map<String, dynamic> json) {
    final rawCounts = _asMap(json['counts']);
    return TrainerClientRosterResponse(
      counts: rawCounts.map((k, v) => MapEntry(k, _asInt(v))),
      items: _asMapList(json['items']).map(TrainerClientRosterItem.fromJson).toList(),
    );
  }

  final Map<String, int> counts;
  final List<TrainerClientRosterItem> items;
}

class TrainerClientNoteModel {
  const TrainerClientNoteModel({
    required this.id,
    required this.trainerId,
    required this.athleteId,
    required this.category,
    required this.content,
    required this.tags,
    required this.isPinned,
    this.createdAt,
    this.updatedAt,
  });

  factory TrainerClientNoteModel.fromJson(Map<String, dynamic> json) {
    return TrainerClientNoteModel(
      id: (json['id'] as String?) ?? '',
      trainerId: (json['trainer_id'] as String?) ?? '',
      athleteId: (json['athlete_id'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'general',
      content: (json['content'] as String?) ?? '',
      tags: _asStringList(json['tags']),
      isPinned: json['is_pinned'] == true,
      createdAt: _asDateOrNull(json['created_at']),
      updatedAt: _asDateOrNull(json['updated_at']),
    );
  }

  final String id;
  final String trainerId;
  final String athleteId;
  final String category;
  final String content;
  final List<String> tags;
  final bool isPinned;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

class TrainerCheckInModel {
  const TrainerCheckInModel({
    required this.id,
    required this.trainerId,
    required this.athleteId,
    required this.submittedBy,
    required this.status,
    this.weightKg,
    this.sleepQuality,
    this.energyLevel,
    this.sorenessLevel,
    this.adherenceScore,
    this.notes,
    this.photos = const <String>[],
    this.trainerFeedback,
    this.reviewedAt,
    this.createdAt,
    this.athlete,
  });

  factory TrainerCheckInModel.fromJson(Map<String, dynamic> json) {
    final athleteRaw = json['athlete'];
    return TrainerCheckInModel(
      id: (json['id'] as String?) ?? '',
      trainerId: (json['trainer_id'] as String?) ?? '',
      athleteId: (json['athlete_id'] as String?) ?? '',
      submittedBy: (json['submitted_by'] as String?) ?? 'athlete',
      status: (json['status'] as String?) ?? 'pending',
      weightKg: _asDoubleOrNull(json['weight_kg']),
      sleepQuality: json['sleep_quality'] != null ? _asInt(json['sleep_quality']) : null,
      energyLevel: json['energy_level'] != null ? _asInt(json['energy_level']) : null,
      sorenessLevel: json['soreness_level'] != null ? _asInt(json['soreness_level']) : null,
      adherenceScore: json['adherence_score'] != null ? _asInt(json['adherence_score']) : null,
      notes: json['notes'] as String?,
      photos: _asStringList(json['photos']),
      trainerFeedback: json['trainer_feedback'] as String?,
      reviewedAt: _asDateOrNull(json['reviewed_at']),
      createdAt: _asDateOrNull(json['created_at']),
      athlete: athleteRaw is Map ? TrainerAthleteBrief.fromJson(_asMap(athleteRaw)) : null,
    );
  }

  final String id;
  final String trainerId;
  final String athleteId;
  final String submittedBy;
  final String status;
  final double? weightKg;
  final int? sleepQuality;
  final int? energyLevel;
  final int? sorenessLevel;
  final int? adherenceScore;
  final String? notes;
  final List<String> photos;
  final String? trainerFeedback;
  final DateTime? reviewedAt;
  final DateTime? createdAt;
  final TrainerAthleteBrief? athlete;
}

class ClientWeightPoint {
  const ClientWeightPoint({
    required this.weight,
    this.bodyFat,
    this.bmi,
    this.recordedAt,
  });

  factory ClientWeightPoint.fromJson(Map<String, dynamic> json) {
    return ClientWeightPoint(
      weight: _asDoubleOrNull(json['weight']) ?? 0,
      bodyFat: _asDoubleOrNull(json['body_fat']),
      bmi: _asDoubleOrNull(json['bmi']),
      recordedAt: _asDateOrNull(json['recorded_at']),
    );
  }

  final double weight;
  final double? bodyFat;
  final double? bmi;
  final DateTime? recordedAt;
}

class ClientProgramBrief {
  const ClientProgramBrief({
    required this.id,
    required this.title,
    required this.isActive,
    this.isExpired = false,
    this.targetCalories,
    this.startDate,
    this.endDate,
    this.sentAt,
  });

  factory ClientProgramBrief.fromJson(Map<String, dynamic> json) {
    return ClientProgramBrief(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'برنامه بدون عنوان',
      isActive: json['is_active'] == true,
      isExpired: json['is_expired'] == true,
      targetCalories: _asDoubleOrNull(json['target_calories']),
      startDate: _asDateOrNull(json['start_date']),
      endDate: _asDateOrNull(json['end_date']),
      sentAt: _asDateOrNull(json['sent_at']),
    );
  }

  final String id;
  final String title;
  final bool isActive;
  final bool isExpired;
  final double? targetCalories;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? sentAt;
}

class ClientSubscriptionBrief {
  const ClientSubscriptionBrief({
    required this.id,
    required this.serviceType,
    required this.status,
    required this.programStatus,
    this.programId,
    this.amountRial = 0,
    this.trainerAmountRial = 0,
    this.escrowStatus = 'in_platform',
    this.createdAt,
    this.expiryDate,
    this.programSentAt,
    this.editableUntil,
  });

  factory ClientSubscriptionBrief.fromJson(Map<String, dynamic> json) {
    return ClientSubscriptionBrief(
      id: (json['id'] as String?) ?? '',
      serviceType: (json['service_type'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      programStatus: (json['program_status'] as String?) ?? '',
      programId: json['program_id'] as String?,
      amountRial: _asInt(json['amount_rial']),
      trainerAmountRial: _asInt(json['trainer_amount_rial']),
      escrowStatus: (json['escrow_status'] as String?) ?? 'in_platform',
      createdAt: _asDateOrNull(json['created_at']),
      expiryDate: _asDateOrNull(json['expiry_date']),
      programSentAt: _asDateOrNull(json['program_sent_at']),
      editableUntil: _asDateOrNull(json['editable_until']),
    );
  }

  final String id;
  final String serviceType;
  final String status;
  final String programStatus;
  final String? programId;
  final int amountRial;
  final int trainerAmountRial;
  final String escrowStatus;
  final DateTime? createdAt;
  final DateTime? expiryDate;
  final DateTime? programSentAt;
  final DateTime? editableUntil;
}

class Client360Overview {
  const Client360Overview({
    required this.relationId,
    required this.relationStatus,
    required this.athlete,
    required this.workoutDays14d,
    required this.workoutPct14d,
    required this.foodDays14d,
    required this.foodPct14d,
    required this.weightHistory,
    required this.workoutPrograms,
    required this.mealPlans,
    required this.subscriptions,
    required this.notes,
    required this.checkIns,
    this.weightDelta,
    this.activityLevel,
    this.gender,
    this.bio,
    this.points = 0,
    this.startDate,
    this.confidentialInfo,
  });

  factory Client360Overview.fromJson(Map<String, dynamic> json) {
    final rel = _asMap(json['relation']);
    final ath = _asMap(json['athlete']);
    final adh = _asMap(json['adherence']);
    final conf = json['confidential_info'];
    return Client360Overview(
      relationId: (rel['id'] as String?) ?? '',
      relationStatus: (rel['status'] as String?) ?? 'active',
      startDate: _asDateOrNull(rel['start_date']),
      athlete: TrainerAthleteBrief.fromJson(ath),
      weightDelta: _asDoubleOrNull(ath['weight_delta']),
      activityLevel: ath['activity_level'] as String?,
      gender: ath['gender'] as String?,
      bio: ath['bio'] as String?,
      points: _asInt(ath['points']),
      workoutDays14d: _asInt(adh['workout_days']),
      workoutPct14d: _asInt(adh['workout_pct']),
      foodDays14d: _asInt(adh['food_days']),
      foodPct14d: _asInt(adh['food_pct']),
      weightHistory: _asMapList(json['weight_history']).map(ClientWeightPoint.fromJson).toList(),
      workoutPrograms: _asMapList(json['workout_programs']).map(ClientProgramBrief.fromJson).toList(),
      mealPlans: _asMapList(json['meal_plans']).map(ClientProgramBrief.fromJson).toList(),
      confidentialInfo: conf is Map ? _asMap(conf) : null,
      subscriptions: _asMapList(json['subscriptions']).map(ClientSubscriptionBrief.fromJson).toList(),
      notes: _asMapList(json['notes']).map(TrainerClientNoteModel.fromJson).toList(),
      checkIns: _asMapList(json['check_ins']).map(TrainerCheckInModel.fromJson).toList(),
    );
  }

  final String relationId;
  final String relationStatus;
  final DateTime? startDate;
  final TrainerAthleteBrief athlete;
  final double? weightDelta;
  final String? activityLevel;
  final String? gender;
  final String? bio;
  final int points;
  final int workoutDays14d;
  final int workoutPct14d;
  final int foodDays14d;
  final int foodPct14d;
  final List<ClientWeightPoint> weightHistory;
  final List<ClientProgramBrief> workoutPrograms;
  final List<ClientProgramBrief> mealPlans;
  final Map<String, dynamic>? confidentialInfo;
  final List<ClientSubscriptionBrief> subscriptions;
  final List<TrainerClientNoteModel> notes;
  final List<TrainerCheckInModel> checkIns;
}

class TrainerOrderDeskItem {
  const TrainerOrderDeskItem({
    required this.id,
    required this.userId,
    required this.athlete,
    required this.serviceType,
    required this.status,
    required this.programStatus,
    required this.escrowStatus,
    this.amountRial = 0,
    this.trainerAmountRial = 0,
    this.waitDays = 0,
    this.isDelayed = false,
    this.canEdit = true,
    this.editHoursLeft = 0,
    this.daysToExpiry = 0,
    this.workoutProgramId,
    this.mealPlanId,
    this.createdAt,
    this.expiryDate,
    this.programSentAt,
  });

  factory TrainerOrderDeskItem.fromJson(Map<String, dynamic> json) {
    return TrainerOrderDeskItem(
      id: (json['id'] as String?) ?? '',
      userId: (json['user_id'] as String?) ?? '',
      athlete: TrainerAthleteBrief.fromJson(_asMap(json['athlete'])),
      serviceType: (json['service_type'] as String?) ?? '',
      status: (json['status'] as String?) ?? '',
      programStatus: (json['program_status'] as String?) ?? '',
      escrowStatus: (json['escrow_status'] as String?) ?? '',
      amountRial: _asInt(json['amount_rial']),
      trainerAmountRial: _asInt(json['trainer_amount_rial']),
      waitDays: _asInt(json['wait_days']),
      isDelayed: json['is_delayed'] == true,
      canEdit: json['can_edit'] == true,
      editHoursLeft: _asInt(json['edit_hours_left']),
      daysToExpiry: _asInt(json['days_to_expiry']),
      workoutProgramId: json['workout_program_id'] as String?,
      mealPlanId: json['meal_plan_id'] as String?,
      createdAt: _asDateOrNull(json['created_at']),
      expiryDate: _asDateOrNull(json['expiry_date']),
      programSentAt: _asDateOrNull(json['program_sent_at']),
    );
  }

  final String id;
  final String userId;
  final TrainerAthleteBrief athlete;
  final String serviceType;
  final String status;
  final String programStatus;
  final String escrowStatus;
  final int amountRial;
  final int trainerAmountRial;
  final int waitDays;
  final bool isDelayed;
  final bool canEdit;
  final int editHoursLeft;
  final int daysToExpiry;
  final String? workoutProgramId;
  final String? mealPlanId;
  final DateTime? createdAt;
  final DateTime? expiryDate;
  final DateTime? programSentAt;
}

class TrainerPendingClientRequest {
  const TrainerPendingClientRequest({
    required this.id,
    required this.athlete,
    this.createdAt,
  });

  factory TrainerPendingClientRequest.fromJson(Map<String, dynamic> json) {
    return TrainerPendingClientRequest(
      id: (json['id'] as String?) ?? '',
      athlete: TrainerAthleteBrief.fromJson(_asMap(json['athlete'])),
      createdAt: _asDateOrNull(json['created_at']),
    );
  }

  final String id;
  final TrainerAthleteBrief athlete;
  final DateTime? createdAt;
}

class TrainerOrderDeskResponse {
  const TrainerOrderDeskResponse({
    required this.counts,
    required this.orders,
    required this.clientRequests,
  });

  factory TrainerOrderDeskResponse.fromJson(Map<String, dynamic> json) {
    final rawCounts = _asMap(json['counts']);
    return TrainerOrderDeskResponse(
      counts: rawCounts.map((k, v) => MapEntry(k, _asInt(v))),
      orders: _asMapList(json['orders']).map(TrainerOrderDeskItem.fromJson).toList(),
      clientRequests: _asMapList(json['client_requests'])
          .map(TrainerPendingClientRequest.fromJson)
          .toList(),
    );
  }

  final Map<String, int> counts;
  final List<TrainerOrderDeskItem> orders;
  final List<TrainerPendingClientRequest> clientRequests;
}

class TrainerProgramTemplateModel {
  const TrainerProgramTemplateModel({
    required this.id,
    required this.kind,
    required this.title,
    required this.durationWeeks,
    required this.payload,
    this.description,
    this.goalTag,
    this.levelTag,
    this.usageCount = 0,
    this.updatedAt,
  });

  factory TrainerProgramTemplateModel.fromJson(Map<String, dynamic> json) {
    return TrainerProgramTemplateModel(
      id: (json['id'] as String?) ?? '',
      kind: (json['kind'] as String?) ?? 'workout',
      title: (json['title'] as String?) ?? '',
      description: json['description'] as String?,
      goalTag: json['goal_tag'] as String?,
      levelTag: json['level_tag'] as String?,
      durationWeeks: _asInt(json['duration_weeks'], 4),
      payload: _asMap(json['payload']),
      usageCount: _asInt(json['usage_count']),
      updatedAt: _asDateOrNull(json['updated_at']),
    );
  }

  final String id;
  final String kind;
  final String title;
  final String? description;
  final String? goalTag;
  final String? levelTag;
  final int durationWeeks;
  final Map<String, dynamic> payload;
  final int usageCount;
  final DateTime? updatedAt;
}

class TrainerLedgerItem {
  const TrainerLedgerItem({
    required this.id,
    required this.type,
    required this.amountRial,
    required this.balanceBeforeRial,
    required this.balanceAfterRial,
    this.reference,
    this.createdAt,
  });

  factory TrainerLedgerItem.fromJson(Map<String, dynamic> json) {
    return TrainerLedgerItem(
      id: (json['id'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      amountRial: _asInt(json['amount_rial']),
      balanceBeforeRial: _asInt(json['balance_before_rial']),
      balanceAfterRial: _asInt(json['balance_after_rial']),
      reference: json['reference'] as String?,
      createdAt: _asDateOrNull(json['created_at']),
    );
  }

  final String id;
  final String type;
  final int amountRial;
  final int balanceBeforeRial;
  final int balanceAfterRial;
  final String? reference;
  final DateTime? createdAt;
}

class TrainerLedgerResponse {
  const TrainerLedgerResponse({
    required this.total,
    required this.balanceRial,
    required this.reservedRial,
    required this.isFrozen,
    required this.items,
  });

  factory TrainerLedgerResponse.fromJson(Map<String, dynamic> json) {
    return TrainerLedgerResponse(
      total: _asInt(json['total']),
      balanceRial: _asInt(json['balance_rial']),
      reservedRial: _asInt(json['reserved_rial']),
      isFrozen: json['is_frozen'] == true,
      items: _asMapList(json['items']).map(TrainerLedgerItem.fromJson).toList(),
    );
  }

  final int total;
  final int balanceRial;
  final int reservedRial;
  final bool isFrozen;
  final List<TrainerLedgerItem> items;
}

class TrainerReviewItem {
  const TrainerReviewItem({
    required this.id,
    required this.rating,
    required this.athlete,
    this.comment,
    this.createdAt,
  });

  factory TrainerReviewItem.fromJson(Map<String, dynamic> json) {
    return TrainerReviewItem(
      id: (json['id'] as String?) ?? '',
      rating: _asInt(json['rating'], 5),
      comment: json['comment'] as String?,
      createdAt: _asDateOrNull(json['created_at']),
      athlete: TrainerAthleteBrief.fromJson(_asMap(json['athlete'])),
    );
  }

  final String id;
  final int rating;
  final String? comment;
  final DateTime? createdAt;
  final TrainerAthleteBrief athlete;
}

class TrainerReviewsSummary {
  const TrainerReviewsSummary({
    required this.averageRating,
    required this.reviewsCount,
    required this.distribution,
    required this.items,
  });

  factory TrainerReviewsSummary.fromJson(Map<String, dynamic> json) {
    final rawDist = _asMap(json['distribution']);
    return TrainerReviewsSummary(
      averageRating: _asDoubleOrNull(json['average_rating']) ?? 0,
      reviewsCount: _asInt(json['reviews_count']),
      distribution: rawDist.map((k, v) => MapEntry(k, _asInt(v))),
      items: _asMapList(json['items']).map(TrainerReviewItem.fromJson).toList(),
    );
  }

  final double averageRating;
  final int reviewsCount;
  final Map<String, int> distribution;
  final List<TrainerReviewItem> items;
}
