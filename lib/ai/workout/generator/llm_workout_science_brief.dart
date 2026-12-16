import 'package:gymaipro/ai/context/coach_context.dart';
import 'package:gymaipro/ai/knowledge/workout_science.dart';

/// Deterministic science prescription injected into the paid LLM prompt.
///
/// Numbers come from [WorkoutScience], not from the model. Citations live in
/// that class; this file only renders operational Persian constraints.
abstract final class LlmWorkoutScienceBrief {
  const LlmWorkoutScienceBrief._();

  static String build({
    required CoachContext context,
    required int daysPerWeek,
    required String experience,
  }) {
    final goal = WorkoutScience.goalFromProfile(
      context.goals,
      '$experience ${context.goals.join(' ')}',
    );
    final chest = WorkoutScience.weeklySetBand(
      goal: goal,
      experience: experience,
      bucket: MuscleBucket.chest,
    );
    final back = WorkoutScience.weeklySetBand(
      goal: goal,
      experience: experience,
      bucket: MuscleBucket.back,
    );
    final quads = WorkoutScience.weeklySetBand(
      goal: goal,
      experience: experience,
      bucket: MuscleBucket.quads,
    );
    final ham = WorkoutScience.weeklySetBand(
      goal: goal,
      experience: experience,
      bucket: MuscleBucket.hamstrings,
    );
    final freq = WorkoutScience.muscleFrequencyForDays(daysPerWeek);
    final (minReps, maxReps) = WorkoutScience.repRange(goal);
    final compoundRest = WorkoutScience.compoundRestSeconds(goal);
    final isolationRest = WorkoutScience.isolationRestSeconds(goal);
    final rir = WorkoutScience.rirGuidance(experience);
    final compoundSets = WorkoutScience.setCountForExercise(
      goal,
      experience,
      true,
    );
    final isolationSets = WorkoutScience.setCountForExercise(
      goal,
      experience,
      false,
    );
    final beginner = WorkoutScience.isBeginnerExperience(experience);
    final split = _splitLine(daysPerWeek: daysPerWeek, beginner: beginner);
    final compoundForSplit =
        (!beginner && daysPerWeek <= 3 && compoundSets < 4)
        ? 4
        : compoundSets;
    final genderRaw = (context.profile['gender'] ?? '').toString().toLowerCase();
    final isFemale =
        genderRaw.contains('female') ||
        genderRaw.contains('زن') ||
        genderRaw.contains('خانم') ||
        genderRaw == 'f';
    final eqJoined = context.equipment.join(' ').toLowerCase();
    final isBodyweightOnly =
        eqJoined.isNotEmpty &&
        (eqJoined.contains('بدون') ||
            eqJoined.contains('وزن بدن') ||
            eqJoined.contains('bodyweight')) &&
        !eqJoined.contains('دمبل') &&
        !eqJoined.contains('هالتر') &&
        !eqJoined.contains('باشگاه') &&
        !eqJoined.contains('دستگاه');
    final priorityRaw =
        context.preferences['priority_muscles'] ??
        context.preferences['focus_muscles'] ??
        context.preferences['target_muscles'];
    final priorityMuscles = priorityRaw == null
        ? ''
        : priorityRaw.toString().trim();

    final extraDirectives = StringBuffer();
    if (priorityMuscles.isNotEmpty && priorityMuscles != '[]') {
      extraDirectives.writeln(
        '- عضلات اولویت‌دار کاربر ($priorityMuscles): ۳ تا ۴ ست هفتگی اضافه نزدیک به سقف MAV بده و حرکت کلیدی آن‌ها را ابتدای جلسه بگذار.',
      );
    }
    if (isFemale) {
      extraDirectives.writeln(
        '- تنظیم تخصصی بانوان: در روزهای پایین‌تنه/تمام‌بدن، حجم باسن و زنجیره خلفی (هیپ‌تراست، پل باسن، رومانیایی، لانگز/بلغاری) را اولویت بده و همزمان بالاتنه متعادل و فرم‌دهنده (پشت، سرشانه، سینه سبک) حفظ کن.',
      );
    }
    if (isBodyweightOnly) {
      extraDirectives.writeln(
        '- تمرین خانگی بدون وزنه: دامنه تکرار را ۱۰ تا ۲۰ با تمپوی کنترل‌شده (۳ ثانیه فاز منفی) تنظیم کن تا تحریک عضلانی کامل باشد.',
      );
    }

    return '''
### نسخه علمی اجباری (از موتور داخلی — حدس نزن)
مراجع عملی: ACSM Position Stand 2009 (فرکانس/تکرار مبتدی)، Schoenfeld 2016–2017 (فرکانس ≥۲× و حجم هفتگی)، Helms/ISSN 2014 و پروتکل RP (Israetel: MEV/MAV/MRV، RIR و دیلود). حرکت‌ها باشگاهی ایران باشند؛ حجم و فرکانس از این جدول خارج نشود.

- هدف کدشده: ${goal.name}
- اسپلیت: $split
- فرکانس هر عضله بزرگ: ${freq}× در هفته${!beginner && daysPerWeek == 3 ? ' (۳روزه PPL: حجم همان جلسه را ۴ ست مرکب بگیر تا حجم هفتگی کم نیاید)' : ''}
- ست سخت هفتگی سینه: حداقل ${chest.min} / هدف ${chest.target} / سقف ${chest.max}
- ست سخت هفتگی پشت: حداقل ${back.min} / هدف ${back.target} / سقف ${back.max}
- ست سخت هفتگی چهارسر: حداقل ${quads.min} / هدف ${quads.target} / سقف ${quads.max}
- ست سخت هفتگی همسترینگ: حداقل ${ham.min} / هدف ${ham.target} (روز پا بدون پشت‌پا/هیپ ناقص است)
- ست هر حرکت مرکب: $compoundForSplit | ایزوله: $isolationSets
- تکرار هدف: ${isBodyweightOnly ? '10–20' : '$minReps–$maxReps'} (مرکب سنگین‌تر، ایزوله تکرار بالاتر)
- استراحت: مرکب ~${compoundRest}s | ایزوله ~${isolationRest}s (در JSON مقدار rest_seconds بگذار)
- شدت: $rir
- تعادل فشار/کشش: حجم پشت ≥ حدود ۸۰٪ حجم سینه (محافظت شانه)
- روز پا: حداقل یک حرکت زنجیره خلفی (پشت‌پا / رومانیایی / هیپ‌تراست)
- نقشه پیشرفت ۴ هفته‌ای (مزوسایکل): هفته ۱–۳ روش Double Progression (ابتدا تکرارها را به سقف بازه برسان، سپس ۲.۵٪ تا ۵٪ وزنه اضافه کن؛ RIR به تدریج ۳→۱)؛ هفته ۴ تثبیت یا دیلود سبک (۳۰٪ کاهش ست در صورت خستگی). در notes هر جلسه گرم‌کردن ۵ دقیقه + ۲ ست سبک حرکت اول را یادآوری کن.
- مبتدی: اول مرکب آشنا، تکنیک بر حجم اضافه؛ پیشرفته: حجم بالاتر نه حرکت عجیب آزمایشگاهی
${extraDirectives.toString()}''';
  }

  static String _splitLine({required int daysPerWeek, required bool beginner}) {
    if (daysPerWeek <= 2) {
      return 'تمام‌بدن $daysPerWeek روز — هر عضله ۲ بار در هفته';
    }
    if (daysPerWeek == 3) {
      return beginner
          ? 'تمام‌بدن ۳ روز (ACSM مبتدی) — هر عضله ۳ بار'
          : 'فشار / کشش / پا — ست مرکب را ۴ تایی بگیر تا حجم هفتگی کم نیاید';
    }
    if (daysPerWeek == 4) {
      return 'بالاتنه / پایین‌تنه ×۲ — هر عضله ۲ بار (بهتر از اسپلیت ۱ جلسه‌ای)';
    }
    if (daysPerWeek == 5) {
      return 'فشار / کشش / پا / بالاتنه / پایین‌تنه (PPL + Upper/Lower) — هر عضله ۲ بار در هفته';
    }
    return 'فشار/کشش/پا ×۲ — هر عضله ۲ بار؛ اسپلیت سینه-تنها / پشت-تنها (۱× در هفته) ممنوع';
  }
}
