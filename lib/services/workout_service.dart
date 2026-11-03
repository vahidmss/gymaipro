import 'package:flutter/foundation.dart';
import 'package:gymaipro/models/exercise.dart' as exercise_model;
import 'package:gymaipro/models/workout.dart';
import 'package:gymaipro/utils/exercise_search.dart';
import 'package:gymaipro/workout_log/models/workout_log.dart' hide WorkoutSet;
import 'package:gymaipro/core/backend_client.dart';

class WorkoutService {
  factory WorkoutService() {
    return _instance;
  }

  WorkoutService._internal();
  static final WorkoutService _instance = WorkoutService._internal();

  Future<List<Workout>> getUserWorkouts(String userId) async {
    try {
      final response = await GymBackend.instance.client
          .from('workouts')
          .select('*, exercises(*)')
          .eq('id', userId)
          .order('created_at', ascending: false);

      return (response as List<dynamic>)
          .map((workout) => Workout.fromJson(workout as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error getting user workouts: $e');
      rethrow;
    }
  }

  Future<Workout> createWorkout(
    String userId,
    String name,
    String description,
    List<exercise_model.Exercise> exercises,
  ) async {
    try {
      final response = await GymBackend.instance.client
          .from('workouts')
          .insert({
            'id': userId,
            'name': name,
            'description': description,
            'created_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      final workout = response;

      // Add exercises to the workout
      for (final exercise in exercises) {
        await GymBackend.instance.client.from('workout_exercises').insert({
          'workout_id': workout['id'],
          'exercise_id': exercise.id,
        });
      }

      return Workout.fromJson(workout);
    } catch (e) {
      debugPrint('Error creating workout: $e');
      rethrow;
    }
  }

  Future<void> updateWorkout(Workout workout) async {
    try {
      await GymBackend.instance.client
          .from('workouts')
          .update({
            'name': workout.name,
            'description': workout.description,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', workout.id);

      // Update exercises
      await GymBackend.instance.client
          .from('workout_exercises')
          .delete()
          .eq('workout_id', workout.id);

      for (final exercise in workout.exercises) {
        await GymBackend.instance.client.from('workout_exercises').insert({
          'workout_id': workout.id,
          'exercise_id': exercise.id,
        });
      }
    } catch (e) {
      debugPrint('Error updating workout: $e');
      rethrow;
    }
  }

  Future<void> deleteWorkout(String workoutId) async {
    try {
      await GymBackend.instance.client
          .from('workouts')
          .delete()
          .eq('id', workoutId);
    } catch (e) {
      debugPrint('Error deleting workout: $e');
      rethrow;
    }
  }

  Future<List<exercise_model.Exercise>> getAllExercises() async {
    try {
      final response = await GymBackend.instance.client
          .from('ai_exercises')
          .select()
          .order('name');

      return (response as List<dynamic>)
          .map(
            (exercise) => exercise_model.Exercise.fromJson(
              exercise as Map<String, dynamic>,
            ),
          )
          .toList();
    } catch (e) {
      debugPrint('Error getting exercises: $e');
      rethrow;
    }
  }

  Future<List<exercise_model.Exercise>> searchExercises(String query) async {
    try {
      // other_names آرایه‌ای است؛ سرچ را سمت کلاینت با نرمال‌سازی فارسی انجام می‌دهیم
      final response = await GymBackend.instance.client
          .from('ai_exercises')
          .select()
          .order('name');

      final all = (response as List<dynamic>)
          .map(
            (exercise) => exercise_model.Exercise.fromJson(
              exercise as Map<String, dynamic>,
            ),
          )
          .toList();

      return ExerciseSearch.filter(all, query);
    } catch (e) {
      debugPrint('Error searching exercises: $e');
      rethrow;
    }
  }

  Future<List<exercise_model.Exercise>> getExercisesByMuscleGroup(
    String muscleGroup,
  ) async {
    try {
      final response = await GymBackend.instance.client
          .from('ai_exercises')
          .select()
          .eq('muscle_group', muscleGroup)
          .order('name');

      return (response as List<dynamic>)
          .map(
            (exercise) => exercise_model.Exercise.fromJson(
              exercise as Map<String, dynamic>,
            ),
          )
          .toList();
    } catch (e) {
      debugPrint('Error getting exercises by muscle group: $e');
      rethrow;
    }
  }

  Future<WorkoutLog> startWorkout(String workoutId, String userId) async {
    try {
      final response = await GymBackend.instance.client
          .from('workout_logs')
          .insert({
            'workout_id': workoutId,
            'id': userId,
            'start_time': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      return WorkoutLog.fromJson(response);
    } catch (e) {
      debugPrint('Error starting workout: $e');
      rethrow;
    }
  }

  Future<void> endWorkout(String logId) async {
    try {
      await GymBackend.instance.client
          .from('workout_logs')
          .update({'end_time': DateTime.now().toIso8601String()})
          .eq('id', logId);
    } catch (e) {
      debugPrint('Error ending workout: $e');
      rethrow;
    }
  }

  Future<void> logSet(String logId, WorkoutSet set) async {
    try {
      await GymBackend.instance.client
          .from('workout_sets')
          .insert(set.toJson()..addAll({'log_id': logId}));
    } catch (e) {
      debugPrint('Error logging set: $e');
      rethrow;
    }
  }

  Future<List<WorkoutLog>> getUserWorkoutHistory(String userId) async {
    try {
      final response = await GymBackend.instance.client
          .from('workout_logs')
          .select('*, sets(*)')
          .eq('id', userId)
          .order('start_time', ascending: false);

      return (response as List<dynamic>)
          .map((log) => WorkoutLog.fromJson(log as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error getting workout history: $e');
      rethrow;
    }
  }
}
