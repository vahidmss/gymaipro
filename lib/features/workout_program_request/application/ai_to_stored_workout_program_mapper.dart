import 'package:gymaipro/ai/knowledge/workout_science.dart';
import 'package:gymaipro/ai/workout/labels/workout_session_labels.dart';
import 'package:gymaipro/ai/workout/models/workout_day.dart' as ai;
import 'package:gymaipro/ai/workout/models/workout_exercise.dart' as ai;
import 'package:gymaipro/ai/workout/models/workout_program.dart' as ai;
import 'package:gymaipro/ai/workout/models/workout_set.dart' as ai;
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart'
    as stored;
import 'package:uuid/uuid.dart';

/// Maps Coach-generated AI [ai.WorkoutProgram] → persisted builder model.
class AiToStoredWorkoutProgramMapper {
  const AiToStoredWorkoutProgramMapper();

  stored.WorkoutProgram map(
    ai.WorkoutProgram program, {
    String? userId,
    String? trainerId,
  }) {
    final days = program.allDays
        .where((day) => day.exercises.any((e) => e.catalogExerciseId > 0))
        .toList(growable: false);
    final uniqueLabels = WorkoutSessionLabels.normalizeParsed(
      days
          .map(
            (day) => day.label.isEmpty
                ? 'روز ${day.dayIndex + 1}'
                : day.label,
          )
          .toList(growable: false),
    );

    final goal = program.goal;
    final isBeginner = WorkoutScience.isBeginnerExperience(
      program.experienceLevel,
    );

    final sessions = <stored.WorkoutSession>[
      for (var i = 0; i < days.length; i++)
        _mapDay(
          days[i],
          label: uniqueLabels[i],
          goal: goal,
          isBeginner: isBeginner,
        ),
    ];

    return stored.WorkoutProgram(
      id: const Uuid().v4(),
      name: program.name.isEmpty ? 'برنامه تمرینی جیم‌آی' : program.name,
      sessions: sessions,
      userId: userId ?? program.userId,
      trainerId: trainerId,
      isSelfServiceAi: true,
      createdAt: program.createdAt,
      updatedAt: program.updatedAt,
    );
  }

  stored.WorkoutSession _mapDay(
    ai.WorkoutDay day, {
    required String label,
    required TrainingGoal goal,
    required bool isBeginner,
  }) {
    final exercises = day.exercises
        .where((exercise) => exercise.catalogExerciseId > 0)
        .map(
          (exercise) => _mapExercise(
            exercise,
            goal: goal,
            isBeginner: isBeginner,
          ),
        )
        .toList(growable: false);

    final dayNoteParts = day.notes
        .map((n) => n.text.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final sessionNotes = dayNoteParts.isNotEmpty
        ? dayNoteParts.join('\n')
        : '۵ دقیقه گرم‌کردن پویا + ۲ ست سبک حرکت اول. ${WorkoutScience.restGuidance(goal)}';

    return stored.WorkoutSession(
      id: day.id.isEmpty ? const Uuid().v4() : day.id,
      day: label,
      exercises: exercises,
      notes: sessionNotes,
    );
  }

  stored.NormalExercise _mapExercise(
    ai.WorkoutExercise exercise, {
    required TrainingGoal goal,
    required bool isBeginner,
  }) {
    final style = exercise.sets.any((set) => set.type == ai.WorkoutSetType.time)
        ? stored.ExerciseStyle.setsTime
        : stored.ExerciseStyle.setsReps;

    final sets = exercise.sets.isEmpty
        ? <stored.ExerciseSet>[
            stored.ExerciseSet(reps: 10),
            stored.ExerciseSet(reps: 10),
            stored.ExerciseSet(reps: 10),
          ]
        : exercise.sets.map(_mapSet).toList(growable: false);

    final isCompound =
        exercise.isCompound ||
        WorkoutScience.isCompoundExercise(exercise.name, '');
    final restSeconds =
        exercise.restSeconds ??
        (style == stored.ExerciseStyle.setsTime
            ? 45
            : (isCompound
                  ? WorkoutScience.compoundRestSeconds(goal)
                  : WorkoutScience.isolationRestSeconds(goal)));

    final noteParts = exercise.notes
        .map((n) => n.text.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final rirFromSet = exercise.sets
        .map((s) => s.rir)
        .whereType<int>()
        .firstOrNull;
    final String? mappedNote;
    if (noteParts.isNotEmpty) {
      mappedNote = noteParts.join(' · ');
    } else if (style == stored.ExerciseStyle.setsReps) {
      final rirLabel = rirFromSet != null
          ? 'RIR $rirFromSet'
          : (isBeginner ? 'RIR ۲–۳' : 'RIR ۱–۲');
      mappedNote =
          '$rirLabel · پس از تکمیل کامل تکرارها با فرم تمیز، جلسه بعد ۲.۵ تا ۵٪ وزنه اضافه کن.';
    } else {
      mappedNote = null;
    }

    return stored.NormalExercise(
      exerciseId: exercise.catalogExerciseId,
      tag: exercise.primaryMuscle,
      style: style,
      sets: sets,
      note: mappedNote,
      restSeconds: restSeconds,
    );
  }

  stored.ExerciseSet _mapSet(ai.WorkoutSet set) {
    return stored.ExerciseSet(
      reps: set.reps,
      timeSeconds: set.timeSeconds,
      weight: set.weightKg,
    );
  }
}
