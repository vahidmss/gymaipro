/// اصول علمی مورد استفاده در موتور برنامه‌نویسی محلی.
/// مراجع: ACSM Guidelines, Schoenfeld (حجم هفتگی)، NSCA Basics.
library;

import 'package:gymaipro/ai/workout/labels/workout_session_labels.dart';

/// هدف تمرینی استاندارد
enum TrainingGoal { hypertrophy, strength, fatLoss, endurance, general }

/// گروه عضلانی برای چیدمان برنامه
enum MuscleBucket {
  chest,
  back,
  shoulders,
  quads,
  hamstrings,
  glutes,
  biceps,
  triceps,
  core,
  calves,
  fullBody,
  cardio,
  other,
}

class WorkoutScience {
  WorkoutScience._();

  /// حجم هفتگی پیشنهادی به‌ازای هر گروه بزرگ (ست × نزدیک به failure)
  static bool isBeginnerExperience(String experience) {
    if (experience.contains('نیمه')) return false;
    return experience.contains('مبتدی');
  }

  static bool isAdvancedExperience(String experience) {
    return experience.contains('پیشرفته') || experience.contains('حرفه');
  }

  static Set<MuscleBucket> priorityBucketsFromText(String text) {
    final t = text.toLowerCase();
    final out = <MuscleBucket>{};
    if (t.contains('سینه') || t.contains('chest')) out.add(MuscleBucket.chest);
    if (t.contains('پشت') || t.contains('back')) out.add(MuscleBucket.back);
    if (t.contains('شانه') || t.contains('shoulder')) {
      out.add(MuscleBucket.shoulders);
    }
    if (t.contains('پا') || t.contains('ران') || t.contains('leg')) {
      out.add(MuscleBucket.quads);
      out.add(MuscleBucket.glutes);
    }
    if (t.contains('بازو') || t.contains('arm')) {
      out.add(MuscleBucket.biceps);
      out.add(MuscleBucket.triceps);
    }
    if (t.contains('شکم') || t.contains('core')) out.add(MuscleBucket.core);
    return out;
  }

  static int weeklySetsForGoal(TrainingGoal goal, String experience) {
    final isBeginner = isBeginnerExperience(experience);
    final isAdvanced = isAdvancedExperience(experience);
    switch (goal) {
      case TrainingGoal.strength:
        if (isBeginner) return 8;
        if (isAdvanced) return 14;
        return 12;
      case TrainingGoal.hypertrophy:
        if (isBeginner) return 10;
        if (isAdvanced) return 18;
        return 14;
      case TrainingGoal.fatLoss:
        return isBeginner ? 10 : 14;
      case TrainingGoal.endurance:
        return isBeginner ? 8 : 12;
      case TrainingGoal.general:
        return isBeginner ? 8 : 12;
    }
  }

  static int exercisesPerSession(String sessionVolumeHint) {
    if (sessionVolumeHint.contains('۵-۶') ||
        sessionVolumeHint.contains('5-6')) {
      return 6;
    }
    if (sessionVolumeHint.contains('۴-۵') ||
        sessionVolumeHint.contains('4-5')) {
      return 5;
    }
    return 4;
  }

  static int setCountForExercise(
    TrainingGoal goal,
    String experience,
    bool isCompound,
  ) {
    final isBeginner = isBeginnerExperience(experience);
    if (goal == TrainingGoal.strength) {
      return isCompound ? (isBeginner ? 4 : 5) : 3;
    }
    if (goal == TrainingGoal.fatLoss) {
      // 3-day PPL hits each muscle once; 3 sets/move undershoots weekly MEV.
      return isCompound ? (isBeginner ? 3 : 4) : 3;
    }
    if (goal == TrainingGoal.endurance) {
      return 3;
    }
    return isCompound ? (isBeginner ? 3 : 4) : 3;
  }

  /// تکرار به‌صورت میانه (برای ExerciseSet.reps)
  static int repsForGoal(TrainingGoal goal, String intensity, int setIndex) {
    if (goal == TrainingGoal.strength) {
      if (intensity == 'سنگین') return setIndex == 0 ? 5 : 4;
      return setIndex == 0 ? 6 : 5;
    }
    if (goal == TrainingGoal.fatLoss) {
      return intensity == 'سبک' ? 15 : 12;
    }
    if (goal == TrainingGoal.endurance) {
      return 15 + (setIndex % 3);
    }
    // hypertrophy / general
    if (intensity == 'سنگین') return setIndex == 0 ? 8 : 6;
    if (intensity == 'سبک') return setIndex == 0 ? 15 : 12;
    return setIndex == 0 ? 12 : 10;
  }

  static TrainingGoal goalFromProfile(List<String> goals, String profileText) {
    final blob = '${goals.join(' ')} $profileText'.toLowerCase();
    final hasFatLoss =
        blob.contains('چربی') ||
        blob.contains('لاغر') ||
        blob.contains('کاهش وزن') ||
        blob.contains('کات') ||
        blob.contains('fat') ||
        blob.contains('cut') ||
        blob.contains('weight loss');
    final hasHypertrophy =
        blob.contains('حجم') ||
        blob.contains('عضله') ||
        blob.contains('هایپرتروفی') ||
        blob.contains('hypertrophy') ||
        blob.contains('muscle') ||
        blob.contains('bulk');
    final hasStrength =
        blob.contains('قدرت') ||
        blob.contains('power') ||
        blob.contains('strength');
    final hasEndurance =
        blob.contains('استقامت') ||
        blob.contains('کاردیو') ||
        blob.contains('endurance');

    if (hasStrength && !hasHypertrophy && !hasFatLoss) {
      return TrainingGoal.strength;
    }
    if (hasFatLoss && !hasHypertrophy) {
      return TrainingGoal.fatLoss;
    }
    if (hasHypertrophy) {
      return TrainingGoal.hypertrophy;
    }
    if (hasFatLoss) {
      return TrainingGoal.fatLoss;
    }
    if (hasStrength) {
      return TrainingGoal.strength;
    }
    if (hasEndurance) {
      return TrainingGoal.endurance;
    }
    return TrainingGoal.general;
  }

  static MuscleBucket muscleBucket(String mainMuscle) {
    final m = mainMuscle.trim().toLowerCase();
    if (m.contains('سینه') || m.contains('chest')) return MuscleBucket.chest;
    // Specific compound/substring buckets MUST precede generic 'پشت' / 'lat'
    // so 'shoulder_lateral', 'پشت پا', and 'پشت بازو' are never misclassified as back.
    if (m.contains('شانه') ||
        m.contains('دلتو') ||
        m.contains('shoulder') ||
        m.contains('deltoid') ||
        m.contains('rear delt')) {
      return MuscleBucket.shoulders;
    }
    if (m.contains('همستر') ||
        m.contains('hamstring') ||
        m.contains('پشت پا') ||
        m.contains('پشت‌ پا') ||
        m.contains('پشت‌پا')) {
      return MuscleBucket.hamstrings;
    }
    if (m.contains('سه‌سر') ||
        m.contains('سه سر') ||
        m.contains('پشت‌بازو') ||
        m.contains('پشت بازو') ||
        m.contains('tricep')) {
      return MuscleBucket.triceps;
    }
    if (m.contains('دوسر') ||
        m.contains('بایسپ') ||
        m.contains('جلوبازو') ||
        m.contains('جلو بازو') ||
        m.contains('bicep')) {
      return MuscleBucket.biceps;
    }
    if (m.contains('پشت') ||
        m.contains('کول') ||
        m.contains('زیربغل') ||
        m.contains('زیر بغل') ||
        m.contains('کمر') ||
        m.contains('back') ||
        m.contains('lat') ||
        m.contains('لت') ||
        m.contains('trap')) {
      return MuscleBucket.back;
    }
    if (m.contains('گلوت') ||
        m.contains('باسن') ||
        m.contains('glute') ||
        m.contains('hip')) {
      return MuscleBucket.glutes;
    }
    if (m.contains('ساق') || m.contains('calf')) return MuscleBucket.calves;
    if (m.contains('چهار') ||
        m.contains('ران') ||
        m.contains('quad') ||
        (m.contains('پا') && !m.contains('پشت') && !m.contains('ساق'))) {
      return MuscleBucket.quads;
    }
    if (m.contains('شکم') ||
        m.contains('کرانچ') ||
        m.contains('پهلو') ||
        m.contains('core') ||
        m.contains('abs') ||
        m.contains('abdominal') ||
        m.contains('oblique') ||
        m.contains('شكم')) {
      return MuscleBucket.core;
    }
    if (m.contains('کاردیو') || m.contains('هوازی') || m.contains('cardio')) {
      return MuscleBucket.cardio;
    }
    if (m.contains('تمام') ||
        m.contains('full') ||
        m.contains('کل بدن') ||
        m.contains('whole')) {
      return MuscleBucket.fullBody;
    }
    return MuscleBucket.other;
  }

  /// برچسب‌های روز برای هر تعداد جلسه در هفته
  static List<String> dayLabels(int daysPerWeek) {
    return WorkoutSessionLabels.forDaysPerWeek(daysPerWeek);
  }

  /// گروه‌های عضلانی هدف هر روز
  static List<Set<MuscleBucket>> bucketsPerDay(int daysPerWeek) {
    final d = daysPerWeek.clamp(2, 6);
    switch (d) {
      case 2:
        return [
          {
            MuscleBucket.chest,
            MuscleBucket.back,
            MuscleBucket.quads,
            MuscleBucket.shoulders,
            MuscleBucket.core,
          },
          {
            MuscleBucket.back,
            MuscleBucket.hamstrings,
            MuscleBucket.glutes,
            MuscleBucket.biceps,
            MuscleBucket.triceps,
            MuscleBucket.core,
          },
        ];
      case 3:
        return [
          {MuscleBucket.chest, MuscleBucket.shoulders, MuscleBucket.triceps},
          {MuscleBucket.back, MuscleBucket.biceps, MuscleBucket.core},
          {
            MuscleBucket.quads,
            MuscleBucket.hamstrings,
            MuscleBucket.glutes,
            MuscleBucket.calves,
          },
        ];
      case 4:
        return [
          {MuscleBucket.chest, MuscleBucket.back, MuscleBucket.shoulders},
          {MuscleBucket.quads, MuscleBucket.hamstrings, MuscleBucket.glutes},
          {MuscleBucket.chest, MuscleBucket.back, MuscleBucket.biceps},
          {MuscleBucket.quads, MuscleBucket.glutes, MuscleBucket.calves},
        ];
      case 5:
        return [
          {MuscleBucket.chest, MuscleBucket.shoulders, MuscleBucket.triceps},
          {MuscleBucket.back, MuscleBucket.biceps},
          {MuscleBucket.quads, MuscleBucket.hamstrings, MuscleBucket.glutes},
          {MuscleBucket.chest, MuscleBucket.back},
          {MuscleBucket.hamstrings, MuscleBucket.glutes, MuscleBucket.calves},
        ];
      default:
        return [
          {MuscleBucket.chest, MuscleBucket.shoulders, MuscleBucket.triceps},
          {MuscleBucket.back, MuscleBucket.biceps},
          {MuscleBucket.quads, MuscleBucket.hamstrings, MuscleBucket.glutes},
          {MuscleBucket.chest, MuscleBucket.shoulders, MuscleBucket.triceps},
          {MuscleBucket.back, MuscleBucket.biceps},
          {MuscleBucket.quads, MuscleBucket.hamstrings, MuscleBucket.glutes},
        ];
    }
  }

  static bool isCompoundExercise(String name, String type) {
    final n = name.toLowerCase();
    if (type.contains('کاردیو') || type.contains('هوازی')) return false;
    const isolationExclusions = [
      'فیس پول',
      'فیس‌پول',
      'face pull',
      'ساق پا',
      'پرس ساق',
      'calf',
      'پشت بازو',
      'پشت‌بازو',
      'جلو بازو',
      'جلوبازو',
      'جلو پا',
      'پشت پا',
      'نشر',
      'قفسه',
      'فلای',
      'کرانچ',
      'شراگ',
      'curl',
      'extension',
      'raise',
      'fly',
      'shrug',
      'pushdown',
      'kickback',
    ];
    if (isolationExclusions.any(n.contains)) return false;
    const compounds = [
      'اسکوات',
      'اسکات',
      'ددلیفت',
      'رومانیایی',
      'پرس',
      'زیر بغل',
      'زیربغل',
      'بارفیکس',
      'قایقی',
      'روئینگ',
      'رویینگ',
      'تی بار',
      'تی‌بار',
      'دیپ',
      'پارالل',
      'هیپ تراست',
      'هیپ‌تراست',
      'لانج',
      'لانگز',
      'چین',
      'لت پول',
      'لت‌پول',
      'پول دان',
      'پول‌دان',
      'شنا سوئدی',
      'شنای سوئدی',
      'row',
      'squat',
      'deadlift',
      'bench',
      'press',
      'pull-up',
      'pull up',
      'pulldown',
      'dip',
      'lunge',
      'thrust',
      'push-up',
      'push up',
    ];
    return compounds.any(n.contains);
  }

  static String restGuidance(TrainingGoal goal) {
    switch (goal) {
      case TrainingGoal.strength:
        return 'استراحت بین ست‌های اصلی: ۲ تا ۳ دقیقه (تک‌مفصلی ۹۰ ثانیه).';
      case TrainingGoal.fatLoss:
        return 'استراحت بین ست‌های چندمفصلی: ۹۰–۱۲۰ ثانیه (برای حفظ قدرت و عضله در کات)؛ تک‌مفصلی: ۴۵–۶۰ ثانیه.';
      case TrainingGoal.endurance:
        return 'استراحت کوتاه (۳۰–۶۰ ثانیه) یا سوپرست کنترل‌شده.';
      default:
        return 'استراحت بین ست‌های چندمفصلی: ۹۰–۱۲۰ ثانیه؛ تک‌مفصلی: ۶۰–۷۵ ثانیه.';
    }
  }

  /// Weekly hard-set band per muscle.
  ///
  /// Hypertrophy dose-response: Schoenfeld, Ogborn & Krieger 2017 (J Sports Sci)
  /// — <5 sets/week inferior; ~10+ better. Practice ceiling from Helms, Aragon
  /// & Fitschen 2014 (JISSN) and RP volume landmarks (Israetel): 10–20 for
  /// trained lifters. Beginners sit at the low end (ACSM 2009 Position Stand).
  /// Caloric-deficit (fatLoss) lowers MRV by ~20% to preserve recovery & strength.
  static WeeklySetBand weeklySetBand({
    required TrainingGoal goal,
    required String experience,
    required MuscleBucket bucket,
  }) {
    final beginner = isBeginnerExperience(experience);
    final advanced = isAdvancedExperience(experience);
    final small =
        bucket == MuscleBucket.biceps ||
        bucket == MuscleBucket.triceps ||
        bucket == MuscleBucket.calves ||
        bucket == MuscleBucket.core;

    switch (goal) {
      case TrainingGoal.strength:
        if (small) {
          return beginner
              ? const WeeklySetBand(min: 4, target: 6, max: 10)
              : const WeeklySetBand(min: 6, target: 8, max: 12);
        }
        if (beginner) return const WeeklySetBand(min: 6, target: 8, max: 12);
        if (advanced) return const WeeklySetBand(min: 10, target: 14, max: 18);
        return const WeeklySetBand(min: 8, target: 12, max: 16);
      case TrainingGoal.fatLoss:
        // Caloric deficit reduces MRV (~20% lower than hypertrophy) so lifters
        // preserve lean mass and mechanical tension without CNS burnout.
        if (small) {
          return beginner
              ? const WeeklySetBand(min: 4, target: 6, max: 8)
              : const WeeklySetBand(min: 6, target: 8, max: 12);
        }
        if (beginner) return const WeeklySetBand(min: 6, target: 8, max: 12);
        if (advanced) return const WeeklySetBand(min: 10, target: 13, max: 18);
        return const WeeklySetBand(min: 8, target: 11, max: 15);
      case TrainingGoal.hypertrophy:
        if (small) {
          return beginner
              ? const WeeklySetBand(min: 4, target: 6, max: 10)
              : const WeeklySetBand(min: 6, target: 10, max: 14);
        }
        if (beginner) return const WeeklySetBand(min: 8, target: 10, max: 14);
        if (advanced) return const WeeklySetBand(min: 12, target: 16, max: 22);
        return const WeeklySetBand(min: 10, target: 14, max: 18);
      case TrainingGoal.endurance:
      case TrainingGoal.general:
        if (small) {
          return const WeeklySetBand(min: 4, target: 6, max: 12);
        }
        return beginner
            ? const WeeklySetBand(min: 6, target: 8, max: 12)
            : const WeeklySetBand(min: 8, target: 12, max: 16);
    }
  }

  /// Sessions per muscle per week. Schoenfeld et al. 2016 (Sports Med):
  /// ≥2x/week beats 1x when volume can be distributed (including 3-day Full Body).
  static int muscleFrequencyForDays(int daysPerWeek) {
    if (daysPerWeek <= 2) return 2;
    if (daysPerWeek == 3) return 2;
    if (daysPerWeek == 4) return 2;
    return 2;
  }

  /// Compound rest (seconds). Schoenfeld et al. 2016 rest-interval review:
  /// ≥2 min favors hypertrophy & strength preservation even during fat loss.
  static int compoundRestSeconds(TrainingGoal goal) {
    switch (goal) {
      case TrainingGoal.strength:
        return 180;
      case TrainingGoal.endurance:
        return 60;
      case TrainingGoal.fatLoss:
        return 120;
      default:
        return 120;
    }
  }

  static int isolationRestSeconds(TrainingGoal goal) {
    switch (goal) {
      case TrainingGoal.strength:
        return 90;
      case TrainingGoal.endurance:
        return 45;
      case TrainingGoal.fatLoss:
        return 60;
      default:
        return 75;
    }
  }

  /// Helms / Zourdos RIR: trained hypertrophy 1–3; beginners 2–4 (no grind).
  static String rirGuidance(String experience) {
    if (isBeginnerExperience(experience)) {
      return 'RIR ۲–۴ (۱–۴ تکرار ذخیره؛ ست آخر را تا خستگی مطلق نبر).';
    }
    return 'RIR ۱–۳ (نزدیک به شکست، بدون از دست دادن فرم).';
  }

  static (int min, int max) repRange(TrainingGoal goal) {
    switch (goal) {
      case TrainingGoal.strength:
        return (3, 6);
      case TrainingGoal.endurance:
        return (12, 20);
      case TrainingGoal.fatLoss:
        return (8, 15);
      default:
        // Hypertrophy across ~6–20 RM (Schoenfeld; Carvalho 2022).
        return (6, 12);
    }
  }
}

/// Inclusive weekly hard-set target for one muscle.
class WeeklySetBand {
  const WeeklySetBand({
    required this.min,
    required this.target,
    required this.max,
  });

  final int min;
  final int target;
  final int max;
}
