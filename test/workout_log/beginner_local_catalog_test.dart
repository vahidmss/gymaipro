import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/services/exercise_service.dart';
import 'package:gymaipro/workout_log/services/beginner_starter_program_service.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'local catalog supports every required beginner slot with original IDs',
    () {
      final snapshot =
          jsonDecode(
                File('backend/prisma/data/exercises.json').readAsStringSync(),
              )
              as Map;
      final rows = (snapshot['items'] as List).cast<Map<String, dynamic>>();
      final exercises = rows
          .map(
            (r) => ExerciseService().exerciseFromBackendRow({
              ...Map<String, dynamic>.from(r['catalogData'] as Map),
              'id': r['id'],
              'name': r['name'],
              'main_muscle': r['mainMuscle'],
              'secondary_muscles': r['secondaryMuscles'],
              'difficulty': r['difficulty'],
              'equipment': r['equipment'],
              'exercise_type': r['exerciseType'],
              'movement_pattern': r['movementPattern'],
              'tips': r['tips'],
            }, includeRichMeta: false),
          )
          .toList();
      expect(exercises.length, greaterThanOrEqualTo(300));
      expect(
        BeginnerStarterProgramService.missingRequiredSlots(exercises),
        isEmpty,
      );
      final program = BeginnerStarterProgramService.buildFromCatalog(exercises);
      expect(program.sessions.length, 3);
      final knownIds = exercises.map((e) => e.id).toSet();
      for (final session in program.sessions) {
        expect(session.exercises.length, greaterThanOrEqualTo(5));
        for (final exercise in session.exercises.cast<NormalExercise>()) {
          expect(knownIds, contains(exercise.exerciseId));
          expect(exercise.sets, isNotEmpty);
        }
      }
      const fixtureOutput = String.fromEnvironment('STARTER_FIXTURE_OUTPUT');
      if (fixtureOutput.isNotEmpty) {
        final file = File(fixtureOutput)..createSync(recursive: true);
        file.writeAsStringSync(
          jsonEncode({
            'program_name': BeginnerStarterProgramService.programDisplayName,
            'data': {
              ...program.toJson(),
              'generated_by': BeginnerStarterProgramService.generatedByKey,
              'starter_version': BeginnerStarterProgramService.programVersion,
            },
          }),
        );
      }
    },
  );
}
