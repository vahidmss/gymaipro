import 'package:gymaipro/ai/exercise/models/exercise_intelligence_query.dart';
import 'package:gymaipro/ai/exercise/models/exercise_intelligence_reason.dart';
import 'package:gymaipro/ai/exercise/models/exercise_profile.dart';
import 'package:gymaipro/ai/exercise/safety/exercise_safety_result.dart';

/// Screens exercises against injury limitations and joint load profiles.
class ExerciseSafetyEngine {
  const ExerciseSafetyEngine();

  ExerciseSafetyResult evaluate({
    required ExerciseProfile exercise,
    required ExerciseIntelligenceQuery query,
  }) {
    final reasons = <ExerciseIntelligenceReason>[];
    var safe = true;

    for (final limitation in query.limitations) {
      if (_isNoInjuryLabel(limitation)) continue;
      final normalized = limitation.toLowerCase();
      if (_kneeLimitation(normalized) && exercise.kneeLoad >= 0.45) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.knee_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Knee load too high for limitation: $limitation',
              'KneeLoad=${exercise.kneeLoad}',
            ],
          ),
        );
      }
      if (_shoulderLimitation(normalized) && exercise.shoulderLoad >= 0.45) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.shoulder_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Shoulder load too high for limitation: $limitation',
              'ShoulderLoad=${exercise.shoulderLoad}',
            ],
          ),
        );
      }
      if (_backLimitation(normalized) && exercise.spineLoad >= 0.45) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.spine_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Spine load too high for limitation: $limitation',
              'SpineLoad=${exercise.spineLoad}',
            ],
          ),
        );
      }
      if (_wristLimitation(normalized) && exercise.wristLoad >= 0.45) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.wrist_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Wrist load too high for limitation: $limitation',
              'WristLoad=${exercise.wristLoad}',
            ],
          ),
        );
      }
      if (_elbowLimitation(normalized) && exercise.elbowLoad >= 0.5) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.elbow_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Elbow load too high for limitation: $limitation',
              'ElbowLoad=${exercise.elbowLoad}',
            ],
          ),
        );
      }
      if (_hipLimitation(normalized) && exercise.hipLoad >= 0.55) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.hip_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Hip load too high for limitation: $limitation',
              'HipLoad=${exercise.hipLoad}',
            ],
          ),
        );
      }
      if (_neckLimitation(normalized) &&
          (exercise.spineLoad >= 0.5 || exercise.shoulderLoad >= 0.75)) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.neck_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'Axial/overhead load too high for neck limitation: $limitation',
            ],
          ),
        );
      }
      if (_ankleLimitation(normalized) && exercise.kneeLoad >= 0.7) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.ankle_risk',
            subject: exercise.canonicalName,
            because: <String>[
              'High-impact / deep-flexion lower load unsafe for ankle: $limitation',
            ],
          ),
        );
      }
      if (_pregnancyOrHypertension(normalized) &&
          (exercise.spineLoad >= 0.7 || exercise.injuryRisk >= 0.65)) {
        safe = false;
        reasons.add(
          ExerciseIntelligenceReason(
            code: 'safety.medical_precaution',
            subject: exercise.canonicalName,
            because: <String>[
              'Heavy axial / Valsalva-prone movement excluded for: $limitation',
            ],
          ),
        );
      }
    }

    final meaningfulLimitations =
        query.limitations.where((item) => !_isNoInjuryLabel(item)).toList();
    if (exercise.injuryRisk >= 0.75 && meaningfulLimitations.isNotEmpty) {
      safe = false;
      reasons.add(
        ExerciseIntelligenceReason(
          code: 'safety.high_injury_risk',
          subject: exercise.canonicalName,
          because: <String>[
            'High injury risk profile',
            'InjuryRisk=${exercise.injuryRisk}',
          ],
        ),
      );
    }

    if (safe) {
      reasons.add(
        ExerciseIntelligenceReason(
          code: 'safety.injury_safe',
          subject: exercise.canonicalName,
          because: <String>['Injury Safe', 'Joint loads within tolerance'],
        ),
      );
    }

    return ExerciseSafetyResult(
      isSafe: safe,
      reasons: List<ExerciseIntelligenceReason>.unmodifiable(reasons),
    );
  }

  bool _kneeLimitation(String limitation) {
    return limitation.contains('زانو') ||
        limitation.contains('knee') ||
        limitation.contains('مینیسک') ||
        limitation.contains('رباط') ||
        limitation.contains('acl') ||
        limitation.contains('پاتلا') ||
        limitation.contains('غضروف');
  }

  bool _shoulderLimitation(String limitation) {
    return limitation.contains('شانه') ||
        limitation.contains('سرشانه') ||
        limitation.contains('کتف') ||
        limitation.contains('روتاتور') ||
        limitation.contains('shoulder');
  }

  bool _backLimitation(String limitation) {
    return limitation.contains('کمر') ||
        limitation.contains('پشت') ||
        limitation.contains('back') ||
        limitation.contains('دیسک') ||
        limitation.contains('سیاتیک') ||
        limitation.contains('ستون فقرات') ||
        limitation.contains('مهره');
  }

  bool _wristLimitation(String limitation) {
    return (limitation.contains('مچ') && !limitation.contains('مچ پا')) ||
        limitation.contains('wrist') ||
        limitation.contains('تونل کارپال');
  }

  bool _elbowLimitation(String limitation) {
    return limitation.contains('آرنج') ||
        limitation.contains('elbow') ||
        limitation.contains('تنیس البو');
  }

  bool _hipLimitation(String limitation) {
    return limitation.contains('لگن') ||
        limitation.contains('کشاله') ||
        limitation.contains('hip');
  }

  bool _neckLimitation(String limitation) {
    return limitation.contains('گردن') || limitation.contains('neck');
  }

  bool _ankleLimitation(String limitation) {
    return limitation.contains('مچ پا') ||
        limitation.contains('آشیل') ||
        limitation.contains('ankle');
  }

  bool _pregnancyOrHypertension(String limitation) {
    return limitation.contains('بارداری') ||
        limitation.contains('حاملگی') ||
        limitation.contains('pregnant') ||
        limitation.contains('فشار خون') ||
        limitation.contains('پرفشاری') ||
        limitation.contains('hypertension');
  }

  bool _isNoInjuryLabel(String limitation) {
    final text = limitation.trim().toLowerCase();
    if (text.isEmpty) return true;
    return text == 'ندارم' ||
        text == 'هیچکدام' ||
        text == 'هیچ کدام' ||
        text == 'none' ||
        text == 'no' ||
        text.contains('ندارم') ||
        text.contains('هیچکدام');
  }
}
