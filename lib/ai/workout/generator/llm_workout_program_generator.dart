import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:gymaipro/ai/config/ai_engine_config.dart';
import 'package:gymaipro/ai/context/coach_context.dart';
import 'package:gymaipro/ai/knowledge/workout_science.dart';
import 'package:gymaipro/ai/services/ai_chat_availability.dart';
import 'package:gymaipro/ai/services/openai_service.dart';
import 'package:gymaipro/ai/exercise/models/exercise_profile_mapper.dart';
import 'package:gymaipro/ai/workout/generator/llm_iran_gym_style.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_catalog_curator.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_science_brief.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_program_sanitizer.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_program_validator.dart';
import 'package:gymaipro/ai/workout/generator/llm_workout_quality_gate.dart';
import 'package:gymaipro/ai/workout_review/runtime/workout_review_runtime.dart';
import 'package:gymaipro/ai/workout/labels/workout_session_labels.dart';
import 'package:gymaipro/ai/workout/models/workout_day.dart';
import 'package:gymaipro/ai/workout/models/workout_exercise.dart';
import 'package:gymaipro/ai/workout/models/workout_note.dart';
import 'package:gymaipro/ai/workout/models/workout_program.dart';
import 'package:gymaipro/ai/workout/models/workout_set.dart';
import 'package:gymaipro/ai/workout/models/workout_week.dart';
import 'package:gymaipro/config/app_config.dart';
import 'package:gymaipro/models/exercise.dart';
import 'package:uuid/uuid.dart';

/// User-facing copy only — never leak validator/repair internals.
const String llmWorkoutProgramUserFailureMessage =
    'ساخت برنامه تموم نشد. دوباره «بساز» را بزن.';

class LlmWorkoutProgramOutcome {
  const LlmWorkoutProgramOutcome.success(this.program) : errorMessage = null;

  const LlmWorkoutProgramOutcome.failure(this.errorMessage) : program = null;

  final WorkoutProgram? program;
  final String? errorMessage;

  bool get isSuccess => program != null;
}

/// LLM decides the program; local engines only curate catalog and validate.
class LlmWorkoutProgramGenerator {
  LlmWorkoutProgramGenerator({OpenAIService? openAi})
    : _openAi = openAi ?? OpenAIService();

  final OpenAIService _openAi;
  static const _uuid = Uuid();
  static const int _maxTokens = 6000;
  static const Duration _timeout = Duration(seconds: 150);

  Future<LlmWorkoutProgramOutcome> generate({
    required CoachContext context,
    required String userId,
    required List<Exercise> catalog,
  }) async {
    if (!AiEngineConfig.canAttemptOpenAi) {
      return const LlmWorkoutProgramOutcome.failure(
        gymAiModelsUnavailableMessage,
      );
    }

    final daysPerWeek = _daysPerWeek(context);
    final curated = LlmWorkoutCatalogCurator.curate(
      catalog,
      equipment: context.equipment,
      restrictions: context.restrictions,
    );
    if (curated.isEmpty) {
      return const LlmWorkoutProgramOutcome.failure(
        llmWorkoutProgramUserFailureMessage,
      );
    }

    final byId = <int, Exercise>{
      for (final exercise in curated) exercise.id: exercise,
    };
    final allowedIds = byId.keys.toSet();
    final curatedList = curated.toList(growable: false);

    try {
      final requestKey = _uuid.v4();
      var prompt = _buildPrompt(context: context, curated: curatedList);
      final program = await _requestAndParse(
        prompt: prompt,
        userId: userId,
        context: context,
        byId: byId,
        daysPerWeek: daysPerWeek,
        requestKey: requestKey,
      );

      if (program == null) {
        return const LlmWorkoutProgramOutcome.failure(
          llmWorkoutProgramUserFailureMessage,
        );
      }

      var current = _localFix(program, curated: curatedList, context: context);
      var issues = _validate(
        current,
        allowedIds: allowedIds,
        daysPerWeek: daysPerWeek,
        context: context,
      );

      // Up to two repair rounds — then local volume/structure fix before final validate.
      for (var attempt = 0; attempt < 2 && issues.isNotEmpty; attempt++) {
        if (kDebugMode) {
          debugPrint(
            '[LlmWorkoutGen] validation issues (repair ${attempt + 1}): '
            '$issues',
          );
        }
        prompt = _buildRepairPrompt(
          originalPrompt: prompt,
          issues: issues,
          previousJson: jsonEncode(_compactProgramJson(current)),
        );
        final repaired = await _requestAndParse(
          prompt: prompt,
          userId: userId,
          context: context,
          byId: byId,
          daysPerWeek: daysPerWeek,
          requestKey: requestKey,
        );
        if (repaired == null) {
          // Keep last sanitized attempt; try local sanitize-only pass below.
          break;
        }
        current = _localFix(repaired, curated: curatedList, context: context);
        issues = _validate(
          current,
          allowedIds: allowedIds,
          daysPerWeek: daysPerWeek,
          context: context,
        );
      }

      if (issues.isNotEmpty) {
        current = _localFix(current, curated: curatedList, context: context);
        issues = _validate(
          current,
          allowedIds: allowedIds,
          daysPerWeek: daysPerWeek,
          context: context,
        );
      }

      // One more local pass if leftover volume/focus noise remains.
      if (issues.isNotEmpty) {
        current = _localFix(current, curated: curatedList, context: context);
        issues = _validate(
          current,
          allowedIds: allowedIds,
          daysPerWeek: daysPerWeek,
          context: context,
        );
      }

      if (issues.isNotEmpty) {
        if (kDebugMode) {
          debugPrint('[LlmWorkoutGen] still invalid after repairs: $issues');
        }
        return const LlmWorkoutProgramOutcome.failure(
          llmWorkoutProgramUserFailureMessage,
        );
      }

      current = await _repairReviewIssues(
        current: current,
        prompt: prompt,
        userId: userId,
        context: context,
        byId: byId,
        daysPerWeek: daysPerWeek,
        curatedList: curatedList,
        allowedIds: allowedIds,
        requestKey: requestKey,
      );

      return LlmWorkoutProgramOutcome.success(current);
    } on OpenAIException catch (e) {
      if (kDebugMode) {
        debugPrint('[LlmWorkoutGen] OpenAIException: $e');
      }
      return const LlmWorkoutProgramOutcome.failure(
        gymAiModelsUnavailableMessage,
      );
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[LlmWorkoutGen] failed: $e\n$st');
      }
      return const LlmWorkoutProgramOutcome.failure(
        gymAiModelsUnavailableMessage,
      );
    }
  }

  WorkoutProgram _localFix(
    WorkoutProgram program, {
    required List<Exercise> curated,
    required CoachContext context,
  }) {
    final sanitized = _sanitize(program, curated: curated);
    return LlmWorkoutProgramSanitizer.meetWeeklyVolume(
      sanitized,
      curatedCatalog: curated,
      goal: WorkoutScience.goalFromProfile(
        context.goals,
        '${_experience(context)} ${context.goals.join(' ')}',
      ),
      experience: _experience(context),
    );
  }

  WorkoutProgram _sanitize(
    WorkoutProgram program, {
    required List<Exercise> curated,
  }) {
    final used = <int>{};
    return LlmWorkoutProgramSanitizer.sanitize(
      program,
      curatedCatalog: curated,
      usedAcrossProgram: used,
    );
  }

  List<String> _validate(
    WorkoutProgram program, {
    required Set<int> allowedIds,
    required int daysPerWeek,
    required CoachContext context,
  }) {
    final experience = _experience(context);
    return LlmWorkoutProgramValidator.validate(
      program,
      allowedExerciseIds: allowedIds,
      expectedDaysPerWeek: daysPerWeek,
      goal: WorkoutScience.goalFromProfile(
        context.goals,
        '$experience ${context.goals.join(' ')}',
      ),
      experience: experience,
    );
  }

  Future<WorkoutProgram> _repairReviewIssues({
    required WorkoutProgram current,
    required String prompt,
    required String userId,
    required CoachContext context,
    required Map<int, Exercise> byId,
    required int daysPerWeek,
    required List<Exercise> curatedList,
    required Set<int> allowedIds,
    String? requestKey,
  }) async {
    final notes = _reviewRepairNotes(current, context, curatedList);
    if (notes.isEmpty) return current;

    if (kDebugMode) {
      debugPrint('[LlmWorkoutGen] review repair: $notes');
    }

    final repaired = await _requestAndParse(
      prompt: _buildRepairPrompt(
        originalPrompt: prompt,
        issues: notes,
        previousJson: jsonEncode(_compactProgramJson(current)),
      ),
      userId: userId,
      context: context,
      byId: byId,
      daysPerWeek: daysPerWeek,
      requestKey: requestKey,
    );
    if (repaired == null) return current;

    final sanitized = _localFix(repaired, curated: curatedList, context: context);
    final issues = _validate(
      sanitized,
      allowedIds: allowedIds,
      daysPerWeek: daysPerWeek,
      context: context,
    );
    return issues.isEmpty ? sanitized : current;
  }

  List<String> _reviewRepairNotes(
    WorkoutProgram program,
    CoachContext context,
    List<Exercise> curated,
  ) {
    try {
      final review = const WorkoutReviewRuntime(enforceCoachV2Gate: false)
          .review(
            program: program,
            context: context,
            catalogProfiles: const ExerciseProfileMapper().fromExercises(
              curated,
            ),
          );
      return LlmWorkoutQualityGate.repairNotes(review);
    } on Object catch (e) {
      if (kDebugMode) {
        debugPrint('[LlmWorkoutGen] review skipped: $e');
      }
      return const <String>[];
    }
  }

  Future<WorkoutProgram?> _requestAndParse({
    required String prompt,
    required String userId,
    required CoachContext context,
    required Map<int, Exercise> byId,
    required int daysPerWeek,
    String? requestKey,
  }) async {
    final content = await _openAi.sendCompletion(
      messages: <Map<String, String>>[
        {
          'role': 'system',
          'content':
              'تو مربی حرفه‌ای بدنسازی هستی. فقط JSON معتبر برمی‌گردانی. '
              'برنامه باید شخصی، ایمن نسبت به آسیب‌ها، و قابل اجرا در باشگاه ایران باشد.',
        },
        {'role': 'user', 'content': prompt},
      ],
      model: AppConfig.aiWorkoutProgramModel,
      temperature: 0.45,
      maxTokens: _maxTokens,
      responseFormat: const <String, dynamic>{'type': 'json_object'},
      requestTimeout: _timeout,
      feature: 'workout_generation',
      requestKey: requestKey,
    );

    return _parseProgram(
      content,
      userId: userId,
      context: context,
      byId: byId,
      daysPerWeek: daysPerWeek,
    );
  }

  String _buildPrompt({
    required CoachContext context,
    required List<Exercise> curated,
  }) {
    final days = _daysPerWeek(context);
    final experience = _experience(context);
    final goals = context.goals.isEmpty ? <String>['عمومی'] : context.goals;
    final sessionMinutes = _sessionMinutes(context);
    final intensity =
        context.preferences['desired_intensity']?.toString() ??
        context.preferences['intensity']?.toString() ??
        'متوسط';

    final catalogLines = curated
        .map((e) {
          final popular = LlmIranGymPopularity.score(e) >= 12 ? '★رایج|' : '';
          return '$popular${e.id}|${e.name}|${e.mainMuscle}|${e.equipment}';
        })
        .join('\n');

    final styleGuide = LlmIranGymStyleGuide.splitGuidance(
      daysPerWeek: days,
      experience: experience,
      goals: goals,
    );
    final scienceBrief = LlmWorkoutScienceBrief.build(
      context: context,
      daysPerWeek: days,
      experience: experience,
    );

    return '''
تو مربی باشگاه ایران هستی. برنامه‌ای بده که کاربر ایرانی در باشگاه معمولی بفهمد و دوست داشته باشد — شبیه برنامه‌های رایگان محبوب، نه حرکات غریب آزمایشگاهی.

### کاربر
- سن: ${context.profile['age'] ?? 'نامشخص'}
- قد: ${context.profile['height'] ?? 'نامشخص'}
- وزن: ${context.profile['weight'] ?? 'نامشخص'}
- جنسیت: ${context.profile['gender'] ?? 'نامشخص'}
- سطح تجربه: $experience
- اهداف: ${goals.join('، ')}
- تجهیزات: ${context.equipment.join('، ')}
- محدودیت‌ها/آسیب‌ها: ${context.restrictions.isEmpty ? 'ندارد' : context.restrictions.join('، ')}
  (فهرست پایین از قبل از حرکات پرخطر برای این آسیب‌ها پاک شده؛ جایگزین ایمن بساز.)
- روز در هفته: $days
- مدت هر جلسه (دقیقه): $sessionMinutes
- شدت مطلوب: $intensity
- ترجیحات: ${context.preferences.entries.map((e) => '${e.key}=${e.value}').join(' | ')}

### سبک رایج در ایران (الگوی ذهنی — برنامه را از کاتالوگ بساز)
$styleGuide

$scienceBrief

### فهرست تمرینات مجاز (فقط از این‌ها)
فرمت: [★رایج|]id|نام|عضله اصلی|تجهیزات
حرکات ★رایج را در اولویت بگذار مگر محدودیت آسیب/تجهیزات مانع شود.
$catalogLines

### الزامات کیفیت
1. نام برنامه: کوتاه و طبیعی مثل مربی باشگاه (مثلاً «چربی‌سوز ۳روزه باشگاهی»).
   ممنوع: «حرکات آشنا»، «با حرکات پایه»، «جذاب با …»، توضیح متا داخل اسم، قالب «برنامه X — N روزه».
2. دقیقاً $days جلسه با نام یکتا و فارسی. قالب اجباری: «روز N — نقش».
   برای $days روز از این الگوی نام‌گذاری استفاده کن:
${_sessionNamingGuide(days, experience)}
   ممنوع: دو جلسه با نام یکسان (مثلاً دو تا فقط «فشار»).
   اگر نقش تکراری است شماره بگذار: بالاتنه ۱ / بالاتنه ۲ یا فشار ۱ / فشار ۲.
3. هر جلسه قدرتی حداقل ۵ حرکت.
4. ترتیب هر روز: عضله‌ها را پشت‌سرهم نگه دار (سینه→سینه، بعد سرشانه، بعد پشت‌بازو). حرکات چندمفصلی اول، تک‌مفصلی بعد، شکم/زمان‌دار همیشه آخر.
5. روز فشار: حداکثر ۳ سینه (۲ پرس + ۱ ایزوله مثل قفسه/کراس) و حداکثر ۲ سرشانه؛ حتماً ۱ پشت‌بازو. پنج پرس پشت‌سرهم ممنوع.
6. روز کشش: پشت/زیربغل با هم، بعد جلوبازو، شکم آخر؛ ممنوع اسکوات/پا/سینه/پشت‌بازو.
7. روز پا: چهارسر با هم → همسترینگ/باسن → ساق → شکم آخر؛ ممنوع سینه/زیربغل/سرشانه.
8. روز بالاتنه: فقط سینه/پشت/سرشانه/بازو/شکم؛ حرکت پا و پایین‌تنه در روز بالاتنه ممنوع.
9. تعداد ست را از «نسخه علمی اجباری» بالا بگیر — برای ۳روزه PPL روی مرکب ۴ ست بگذار تا حجم هفتگی کم نیاید.
10. فقط exercise_id از فهرست؛ بین روزها حرکت تکراری نگذار.
11. حرکات ★رایج را ترجیح بده وقتی موجودند.
12. در notes ننویس «هر هفته ۲.۵ کیلو اضافه کن». از اصل Double Progression و کنترل فرم بگو (ابتدا رسیدن به سقف تکرار با RIR مناسب، سپس افزایش تدریجی وزنه).

### JSON خروجی (فقط همین)
{
  "program_name": "نام کوتاه طبیعی فارسی",
  "sessions": [
    {
      "name": "برچسب روز",
      "notes": "گرم‌کردن ۵ دقیقه + ۲ ست سبک حرکت اول؛ نکته پیشرفت جلسه",
      "exercises": [
        {
          "exercise_id": 1234,
          "name": "نام دقیق از فهرست",
          "style": "sets_reps",
          "rest_seconds": 120,
          "rir": 2,
          "tempo": "3-0-1-0",
          "note": "نکته کوتاه فرم یا پیشرفت",
          "sets": [{"reps": 10}, {"reps": 10}, {"reps": 8}]
        }
      ]
    }
  ]
}

برای کاردیو از style=sets_time و sets با time_seconds استفاده کن.
فقط JSON برگردان.
''';
  }

  String _buildRepairPrompt({
    required String originalPrompt,
    required List<String> issues,
    required String previousJson,
  }) {
    return '''
$originalPrompt

### اصلاح اجباری
برنامه قبلی این ایرادها را داشت — همان را اصلاح کن و JSON کامل جدید بده:
${issues.map((i) => '- $i').join('\n')}

برنامه قبلی:
$previousJson
''';
  }

  WorkoutProgram? _parseProgram(
    String raw, {
    required String userId,
    required CoachContext context,
    required Map<int, Exercise> byId,
    required int daysPerWeek,
  }) {
    final data = _decodeJsonObject(raw);
    if (data == null) return null;

    final sessionsRaw = data['sessions'];
    if (sessionsRaw is! List || sessionsRaw.isEmpty) return null;

    final nameByNormalized = <String, Exercise>{
      for (final exercise in byId.values)
        _normalizeName(exercise.name): exercise,
    };

    final days = <WorkoutDay>[];
    var dayIndex = 0;
    for (final item in sessionsRaw) {
      if (item is! Map) continue;
      final session = Map<String, dynamic>.from(item);
      final label = (session['name'] ?? session['day'] ?? 'روز ${dayIndex + 1}')
          .toString()
          .trim();
      final exercisesRaw = session['exercises'];
      if (exercisesRaw is! List) continue;

      final sessionNoteText = (session['notes'] ?? session['note'] ?? '')
          .toString()
          .trim();
      final sessionNotes = sessionNoteText.isEmpty
          ? const <WorkoutNote>[]
          : <WorkoutNote>[
              WorkoutNote(
                id: _uuid.v4(),
                text: sessionNoteText,
                scope: WorkoutNoteScope.day,
              ),
            ];
      final goal = WorkoutScience.goalFromProfile(
        context.goals,
        '${_experience(context)} ${context.goals.join(' ')}',
      );

      final exercises = <WorkoutExercise>[];
      var order = 0;
      for (final exItem in exercisesRaw) {
        if (exItem is! Map) continue;
        final ex = Map<String, dynamic>.from(exItem);
        final providedId =
            int.tryParse(ex['exercise_id']?.toString() ?? '') ?? 0;
        final providedName = (ex['name'] ?? ex['tag'] ?? '').toString().trim();

        Exercise? catalogExercise = byId[providedId];
        if (catalogExercise == null && providedName.isNotEmpty) {
          catalogExercise = nameByNormalized[_normalizeName(providedName)];
        }
        if (catalogExercise == null) continue;

        final isCompound = WorkoutScience.isCompoundExercise(
          catalogExercise.name,
          catalogExercise.exerciseType,
        );
        final style = (ex['style']?.toString() ?? 'sets_reps').toLowerCase();
        final parsedRir = int.tryParse(ex['rir']?.toString() ?? '')?.clamp(0, 5);
        final rawSets = _parseSets(ex, preferTime: style.contains('time'));
        final sets = parsedRir == null
            ? rawSets
            : rawSets
                  .map(
                    (s) => WorkoutSet(
                      id: s.id,
                      order: s.order,
                      type: s.type,
                      reps: s.reps,
                      timeSeconds: s.timeSeconds,
                      weightKg: s.weightKg,
                      rir: s.rir ?? parsedRir,
                      progression: s.progression,
                    ),
                  )
                  .toList(growable: false);

        final parsedRest = int.tryParse(
          (ex['rest_seconds'] ?? ex['restSeconds'] ?? '').toString(),
        );
        final restSeconds = parsedRest != null && parsedRest >= 20
            ? parsedRest.clamp(30, 240)
            : (isCompound
                  ? WorkoutScience.compoundRestSeconds(goal)
                  : WorkoutScience.isolationRestSeconds(goal));

        final noteParts = <String>[];
        if (parsedRir != null) {
          noteParts.add('RIR $parsedRir');
        }
        final tempo = (ex['tempo'] ?? '').toString().trim();
        if (tempo.isNotEmpty && tempo.length <= 16) {
          noteParts.add('تمپو $tempo');
        }
        final rawNote = (ex['note'] ?? ex['notes'] ?? '').toString().trim();
        if (rawNote.isNotEmpty) {
          noteParts.add(rawNote);
        }
        final exerciseNotes = noteParts.isEmpty
            ? const <WorkoutNote>[]
            : <WorkoutNote>[
                WorkoutNote(
                  id: _uuid.v4(),
                  text: noteParts.join(' · '),
                  scope: WorkoutNoteScope.exercise,
                ),
              ];

        exercises.add(
          WorkoutExercise(
            id: _uuid.v4(),
            catalogExerciseId: catalogExercise.id,
            name: catalogExercise.name,
            primaryMuscle: catalogExercise.mainMuscle,
            secondaryMuscles: catalogExercise.secondaryMuscles
                .split(RegExp('[,،/|]'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList(growable: false),
            equipment: catalogExercise.equipment,
            difficulty: catalogExercise.difficulty,
            isCompound: isCompound,
            restSeconds: restSeconds,
            order: order,
            sets: sets,
            notes: exerciseNotes,
          ),
        );
        order++;
      }

      if (exercises.isEmpty) continue;
      days.add(
        WorkoutDay(
          id: _uuid.v4(),
          dayIndex: dayIndex,
          label: label.isEmpty ? 'روز ${dayIndex + 1}' : label,
          notes: sessionNotes,
          exercises: exercises,
        ),
      );
      dayIndex++;
    }

    if (days.isEmpty) return null;

    final uniqueLabels = WorkoutSessionLabels.normalizeParsed(
      days.map((d) => d.label).toList(growable: false),
    );
    final normalizedDays = <WorkoutDay>[
      for (var i = 0; i < days.length; i++)
        WorkoutDay(
          id: days[i].id,
          dayIndex: i,
          label: uniqueLabels[i],
          notes: days[i].notes,
          exercises: days[i].exercises,
        ),
    ];

    final now = DateTime.now();
    final programName = (data['program_name'] ?? data['name'] ?? '')
        .toString()
        .trim();

    return WorkoutProgram(
      id: _uuid.v4(),
      userId: userId,
      name: programName.isEmpty ? 'برنامه اختصاصی جیم‌آی' : programName,
      goal: _goalFromContext(context),
      experienceLevel: _experience(context),
      daysPerWeek: daysPerWeek > 0 ? daysPerWeek : normalizedDays.length,
      sessionDurationMinutes: _sessionMinutes(context),
      weeks: <WorkoutWeek>[
        WorkoutWeek(id: _uuid.v4(), weekIndex: 0, days: normalizedDays),
      ],
      createdAt: now,
      updatedAt: now,
    );
  }

  String _sessionNamingGuide(int days, String experience) {
    final labels = WorkoutSessionLabels.forProfile(
      daysPerWeek: days,
      beginner: WorkoutScience.isBeginnerExperience(experience),
    );
    return labels.map((l) => '   - $l').join('\n');
  }

  List<WorkoutSet> _parseSets(
    Map<String, dynamic> exerciseData, {
    required bool preferTime,
  }) {
    final raw = exerciseData['sets'] ?? exerciseData['sets_details'];
    if (raw is! List || raw.isEmpty) {
      return List<WorkoutSet>.generate(
        3,
        (i) => WorkoutSet(
          id: _uuid.v4(),
          order: i,
          type: WorkoutSetType.reps,
          reps: 10,
        ),
      );
    }

    final sets = <WorkoutSet>[];
    var order = 0;
    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final time = int.tryParse(
        (map['time_seconds'] ?? map['timeSeconds'] ?? '').toString(),
      );
      final reps = int.tryParse((map['reps'] ?? '').toString());
      if (preferTime || (time != null && time > 0 && reps == null)) {
        sets.add(
          WorkoutSet(
            id: _uuid.v4(),
            order: order,
            type: WorkoutSetType.time,
            timeSeconds: time ?? 600,
          ),
        );
      } else {
        sets.add(
          WorkoutSet(
            id: _uuid.v4(),
            order: order,
            type: WorkoutSetType.reps,
            reps: reps ?? 10,
          ),
        );
      }
      order++;
    }
    return sets.isEmpty
        ? <WorkoutSet>[
            WorkoutSet(
              id: _uuid.v4(),
              order: 0,
              type: WorkoutSetType.reps,
              reps: 10,
            ),
          ]
        : sets;
  }

  Map<String, dynamic>? _decodeJsonObject(String raw) {
    var clean = raw.trim();
    if (clean.contains('```')) {
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start >= 0 && end > start) {
        clean = clean.substring(start, end + 1);
      }
    }
    try {
      final decoded = jsonDecode(clean);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start >= 0 && end > start) {
        try {
          final decoded = jsonDecode(clean.substring(start, end + 1));
          if (decoded is Map<String, dynamic>) return decoded;
          if (decoded is Map) return Map<String, dynamic>.from(decoded);
        } catch (_) {
          return null;
        }
      }
    }
    return null;
  }

  Map<String, Object?> _compactProgramJson(WorkoutProgram program) {
    return <String, Object?>{
      'program_name': program.name,
      'sessions': program.allDays
          .map(
            (day) => <String, Object?>{
              'name': day.label,
              'exercises': day.exercises
                  .map(
                    (e) => <String, Object?>{
                      'exercise_id': e.catalogExerciseId,
                      'name': e.name,
                      'sets': e.sets
                          .map(
                            (s) => s.type == WorkoutSetType.time
                                ? <String, Object?>{
                                    'time_seconds': s.timeSeconds,
                                  }
                                : <String, Object?>{'reps': s.reps},
                          )
                          .toList(),
                    },
                  )
                  .toList(),
            },
          )
          .toList(),
    };
  }

  int _daysPerWeek(CoachContext context) {
    final prefs = context.preferences;
    final raw =
        prefs['workout_days'] ??
        prefs['days_per_week'] ??
        prefs['training_days'] ??
        context.profile['days_per_week'] ??
        context.profile['bb_days_per_week'] ??
        context.profile['preferred_training_days'];
    final parsed = int.tryParse(raw?.toString() ?? '');
    if (parsed != null && parsed >= 2 && parsed <= 7) return parsed;
    return 3;
  }

  int _sessionMinutes(CoachContext context) {
    final raw =
        context.preferences['session_minutes'] ??
        context.preferences['session_duration'] ??
        context.profile['session_minutes'];
    return int.tryParse(raw?.toString() ?? '') ?? 60;
  }

  String _experience(CoachContext context) {
    final raw =
        context.profile['experience_level'] ??
        context.preferences['experience'] ??
        context.profile['experience'];
    final text = raw?.toString().trim() ?? '';
    return text.isEmpty ? 'متوسط' : text;
  }

  TrainingGoal _goalFromContext(CoachContext context) {
    final text = context.goals.join(' ').toLowerCase();
    if (text.contains('چربی') || text.contains('fat')) {
      return TrainingGoal.fatLoss;
    }
    if (text.contains('حجم') || text.contains('hypertrophy')) {
      return TrainingGoal.hypertrophy;
    }
    if (text.contains('قدرت') || text.contains('strength')) {
      return TrainingGoal.strength;
    }
    if (text.contains('استقامت') || text.contains('endurance')) {
      return TrainingGoal.endurance;
    }
    return TrainingGoal.general;
  }

  String _normalizeName(String name) {
    return name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll('ي', 'ی')
        .replaceAll('ك', 'ک');
  }
}
