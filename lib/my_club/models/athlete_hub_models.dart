class AthleteActiveProgramBrief {
  const AthleteActiveProgramBrief({
    required this.id,
    required this.title,
    this.sessionsCount = 0,
    this.expiryDate,
    this.isExpired = false,
  });

  factory AthleteActiveProgramBrief.fromJson(Map<String, dynamic> json) {
    return AthleteActiveProgramBrief(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'برنامه فعال',
      sessionsCount: (json['sessions_count'] as num?)?.toInt() ?? 0,
      expiryDate: json['expiry_date'] != null
          ? DateTime.tryParse(json['expiry_date'].toString())
          : null,
      isExpired: json['is_expired'] == true,
    );
  }

  final String id;
  final String title;
  final int sessionsCount;
  final DateTime? expiryDate;
  final bool isExpired;
}

class AthleteWorkoutToday {
  const AthleteWorkoutToday({
    required this.hasLogged,
    required this.setsCount,
    required this.exercisesCount,
    required this.volumeKg,
  });

  factory AthleteWorkoutToday.fromJson(Map<String, dynamic> json) {
    return AthleteWorkoutToday(
      hasLogged: json['has_logged'] == true,
      setsCount: (json['sets_count'] as num?)?.toInt() ?? 0,
      exercisesCount: (json['exercises_count'] as num?)?.toInt() ?? 0,
      volumeKg: (json['volume_kg'] as num?)?.toDouble() ?? 0,
    );
  }

  final bool hasLogged;
  final int setsCount;
  final int exercisesCount;
  final double volumeKg;
}

class AthleteNutritionToday {
  const AthleteNutritionToday({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.targetCalories,
    required this.targetProtein,
    required this.targetCarbs,
    required this.targetFat,
    required this.loggedItemsCount,
    required this.supplementsTotal,
    required this.supplementsCompleted,
  });

  factory AthleteNutritionToday.fromJson(Map<String, dynamic> json) {
    return AthleteNutritionToday(
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      protein: (json['protein'] as num?)?.toDouble() ?? 0,
      carbs: (json['carbs'] as num?)?.toDouble() ?? 0,
      fat: (json['fat'] as num?)?.toDouble() ?? 0,
      targetCalories: (json['target_calories'] as num?)?.toInt() ?? 2000,
      targetProtein: (json['target_protein'] as num?)?.toInt() ?? 140,
      targetCarbs: (json['target_carbs'] as num?)?.toInt() ?? 220,
      targetFat: (json['target_fat'] as num?)?.toInt() ?? 65,
      loggedItemsCount: (json['logged_items_count'] as num?)?.toInt() ?? 0,
      supplementsTotal: (json['supplements_total'] as num?)?.toInt() ?? 0,
      supplementsCompleted:
          (json['supplements_completed'] as num?)?.toInt() ?? 0,
    );
  }

  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final int targetCalories;
  final int targetProtein;
  final int targetCarbs;
  final int targetFat;
  final int loggedItemsCount;
  final int supplementsTotal;
  final int supplementsCompleted;
}

class AthleteWaterToday {
  const AthleteWaterToday({required this.amountMl, required this.targetMl});

  factory AthleteWaterToday.fromJson(Map<String, dynamic> json) {
    return AthleteWaterToday(
      amountMl: (json['amount_ml'] as num?)?.toInt() ?? 0,
      targetMl: (json['target_ml'] as num?)?.toInt() ?? 2500,
    );
  }

  final int amountMl;
  final int targetMl;

  AthleteWaterToday copyWith({int? amountMl, int? targetMl}) =>
      AthleteWaterToday(
        amountMl: amountMl ?? this.amountMl,
        targetMl: targetMl ?? this.targetMl,
      );
}

class ExercisePrRecord {
  const ExercisePrRecord({
    required this.exerciseId,
    required this.maxWeightKg,
    required this.maxReps,
    required this.best1RmKg,
    required this.bestVolumeKg,
    required this.bestDate,
    this.exerciseName,
  });

  factory ExercisePrRecord.fromJson(Map<String, dynamic> json) {
    return ExercisePrRecord(
      exerciseId: (json['exercise_id'] as num?)?.toInt() ?? 0,
      exerciseName: json['exercise_name']?.toString(),
      maxWeightKg: (json['max_weight_kg'] as num?)?.toDouble() ?? 0,
      maxReps: (json['max_reps'] as num?)?.toInt() ?? 0,
      best1RmKg: (json['best_1rm_kg'] as num?)?.toDouble() ?? 0,
      bestVolumeKg: (json['best_volume_kg'] as num?)?.toDouble() ?? 0,
      bestDate: json['best_date']?.toString() ?? '',
    );
  }

  final int exerciseId;
  final String? exerciseName;
  final double maxWeightKg;
  final int maxReps;
  final double best1RmKg;
  final double bestVolumeKg;
  final String bestDate;

  static double estimateEpley1Rm(double weightKg, int reps) {
    if (weightKg <= 0 || reps <= 0) return 0;
    if (reps == 1) return (weightKg * 10).roundToDouble() / 10;
    return ((weightKg * (1 + reps / 30)) * 10).roundToDouble() / 10;
  }
}

class AthleteTodaySummary {
  const AthleteTodaySummary({
    required this.date,
    required this.streakDays,
    required this.points,
    required this.weeklyWorkoutDays,
    required this.totalWorkouts30d,
    required this.workoutToday,
    required this.nutritionToday,
    required this.waterToday,
    required this.recentPrs,
    this.activeWorkoutProgram,
    this.activeMealPlan,
  });

  factory AthleteTodaySummary.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> asMap(Object? raw) {
      if (raw is Map<String, dynamic>) return raw;
      if (raw is Map) return Map<String, dynamic>.from(raw);
      return const <String, dynamic>{};
    }

    final rawWorkout = json['active_workout_program'];
    final rawMeal = json['active_meal_plan'];
    final rawPrs = json['recent_prs'] as List<dynamic>? ?? const [];

    return AthleteTodaySummary(
      date: json['date']?.toString() ?? '',
      streakDays: (json['streak_days'] as num?)?.toInt() ?? 0,
      points: (json['points'] as num?)?.toInt() ?? 0,
      weeklyWorkoutDays: (json['weekly_workout_days'] as num?)?.toInt() ?? 0,
      totalWorkouts30d: (json['total_workouts_30d'] as num?)?.toInt() ?? 0,
      activeWorkoutProgram: rawWorkout is Map
          ? AthleteActiveProgramBrief.fromJson(asMap(rawWorkout))
          : null,
      activeMealPlan: rawMeal is Map
          ? AthleteActiveProgramBrief.fromJson(asMap(rawMeal))
          : null,
      workoutToday: AthleteWorkoutToday.fromJson(asMap(json['workout_today'])),
      nutritionToday: AthleteNutritionToday.fromJson(
        asMap(json['nutrition_today']),
      ),
      waterToday: AthleteWaterToday.fromJson(asMap(json['water_today'])),
      recentPrs: rawPrs
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => ExercisePrRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  final String date;
  final int streakDays;
  final int points;
  final int weeklyWorkoutDays;
  final int totalWorkouts30d;
  final AthleteActiveProgramBrief? activeWorkoutProgram;
  final AthleteActiveProgramBrief? activeMealPlan;
  final AthleteWorkoutToday workoutToday;
  final AthleteNutritionToday nutritionToday;
  final AthleteWaterToday waterToday;
  final List<ExercisePrRecord> recentPrs;

  AthleteTodaySummary copyWith({AthleteWaterToday? waterToday}) =>
      AthleteTodaySummary(
        date: date,
        streakDays: streakDays,
        points: points,
        weeklyWorkoutDays: weeklyWorkoutDays,
        totalWorkouts30d: totalWorkouts30d,
        activeWorkoutProgram: activeWorkoutProgram,
        activeMealPlan: activeMealPlan,
        workoutToday: workoutToday,
        nutritionToday: nutritionToday,
        waterToday: waterToday ?? this.waterToday,
        recentPrs: recentPrs,
      );
}
