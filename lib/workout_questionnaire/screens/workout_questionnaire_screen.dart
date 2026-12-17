import 'package:flutter/material.dart';
import 'package:gymaipro/ai/services/ai_chat_availability.dart';
import 'package:gymaipro/ai/services/ai_workout_generator_service.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/services/active_program_service.dart';
import 'package:gymaipro/services/ai_trainer_service.dart';
import 'package:gymaipro/utils/auth_helper.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:gymaipro/utils/widget_safety_utils.dart';
import 'package:gymaipro/workout_questionnaire/models/workout_questionnaire_models.dart';
import 'package:gymaipro/workout_questionnaire/services/questionnaire_local_storage_service.dart';
import 'package:gymaipro/workout_questionnaire/services/questionnaire_questions_service.dart';
import 'package:gymaipro/workout_questionnaire/widgets/question_widget.dart';
import 'package:gymaipro/workout_plan_builder/models/workout_program.dart';
import 'package:gymaipro/workout_plan_builder/services/workout_program_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class WorkoutQuestionnaireScreen extends StatefulWidget {
  const WorkoutQuestionnaireScreen({super.key});

  @override
  State<WorkoutQuestionnaireScreen> createState() =>
      _WorkoutQuestionnaireScreenState();
}

class _WorkoutQuestionnaireScreenState
    extends State<WorkoutQuestionnaireScreen> {
  final QuestionnaireQuestionsService _questionsService =
      QuestionnaireQuestionsService();
  final QuestionnaireLocalStorageService _localStorage =
      QuestionnaireLocalStorageService();
  bool _isGenerationDialogOpen = false;
  final PageController _pageController = PageController();

  List<WorkoutQuestion> _questions = [];
  Map<String, WorkoutQuestionResponse> _responses = {};
  String? _userId;
  int _currentQuestionIndex = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    debugPrint('=== WorkoutQuestionnaireScreen initState ===');
    // بارگذاری پرسشنامه با تاخیر
    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint('=== شروع بارگذاری پرسشنامه ===');
      _loadQuestionnaire();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // بارگذاری مجدد پاسخ‌ها از SharedPreferences وقتی صفحه دوباره نمایش داده می‌شود
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshResponses();
    });
  }

  /// بارگذاری مجدد پاسخ‌ها از SharedPreferences
  Future<void> _refreshResponses() async {
    try {
      _userId ??= await AuthHelper.getCurrentUserId();
      if (_userId == null) {
        return;
      }

      final responses = await _localStorage.getResponses(_userId!);
      SafeSetState.call(this, () {
        _responses = responses;
      });
      debugPrint(
        'پاسخ‌ها از SharedPreferences بارگذاری شدند: ${responses.keys.length} پاسخ',
      );
    } catch (e) {
      debugPrint('خطا در بارگذاری مجدد پاسخ‌ها: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadQuestionnaire() async {
    if (!mounted) return;

    SafeSetState.call(this, () => _isLoading = true);

    try {
      // دریافت شناسه کاربر واقعی
      _userId = await AuthHelper.getCurrentUserId();
      if (_userId == null) {
        debugPrint('هیچ کاربری وارد نشده است');
        SafeSetState.call(this, () => _isLoading = false);
        return;
      }

      debugPrint('کاربر واقعی وارد شده: $_userId');
      debugPrint('شروع بارگذاری پرسشنامه برای کاربر: $_userId');

      // دریافت سوالات از فایل JSON محلی
      final questions = await _questionsService.getQuestions(forceReload: true);
      debugPrint('تعداد سوالات دریافت شده: ${questions.length}');

      // دریافت پاسخ‌های ذخیره شده از SharedPreferences
      final savedResponses = await _localStorage.getResponses(_userId!);
      debugPrint('تعداد پاسخ‌های ذخیره شده: ${savedResponses.length}');

      SafeSetState.call(this, () {
        _questions = questions;
        _responses = savedResponses;
      });
    } catch (e) {
      debugPrint('خطا در بارگذاری پرسشنامه: $e');
    } finally {
      SafeSetState.call(this, () => _isLoading = false);
    }
  }

  void _showError(String message) {
    // فقط در build method استفاده شود
    debugPrint('Error: $message');
    // حذف ScaffoldMessenger برای جلوگیری از ارور
  }

  /// به‌روزرسانی پاسخ در حافظه محلی و ذخیره در SharedPreferences
  Future<void> _updateLocalResponse(
    WorkoutQuestion question,
    dynamic answer,
  ) async {
    if (_userId == null) {
      _userId = await AuthHelper.getCurrentUserId();
      if (_userId == null) return;
    }

    final existingResponse = _responses[question.id];
    final updated = WorkoutQuestionResponse(
      questionId: question.id,
      answerText: answer is String ? answer : existingResponse?.answerText,
      answerNumber: answer is double ? answer : existingResponse?.answerNumber,
      answerChoices: answer is List<String>
          ? answer
          : (existingResponse?.answerChoices ?? []),
    );

    SafeSetState.call(this, () {
      _responses[question.id] = updated;
    });

    // ذخیره در SharedPreferences (بدون await برای سرعت)
    _localStorage.saveSingleResponse(_userId!, question.id, updated);
  }

  // تابع کمکی برای مقایسه لیست‌ها

  Future<void> _nextQuestion() async {
    debugPrint(
      'دکمه بعدی کلیک شد. سوال فعلی: $_currentQuestionIndex از ${_questions.length - 1}',
    );

    // ذخیره پاسخ‌ها در SharedPreferences قبل از رفتن به سوال بعدی
    if (_userId != null && _responses.isNotEmpty) {
      await _localStorage.saveResponses(_userId!, _responses);
    }

    if (_currentQuestionIndex < _questions.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      debugPrint('آخرین سوال - شروع تکمیل پرسشنامه...');
      _completeQuestionnaire();
    }
  }

  Future<void> _previousQuestion() async {
    if (_currentQuestionIndex > 0) {
      // ذخیره پاسخ‌ها در SharedPreferences قبل از رفتن به سوال قبلی
      if (_userId != null && _responses.isNotEmpty) {
        await _localStorage.saveResponses(_userId!, _responses);
      }

      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _completeQuestionnaire() async {
    debugPrint('\n=== شروع تکمیل پرسشنامه ===');
    debugPrint('تعداد پاسخ‌های جمع‌آوری شده: ${_responses.length}');
    try {
      // ذخیره نهایی همه پاسخ‌ها در SharedPreferences
      if (_userId != null && _responses.isNotEmpty) {
        debugPrint('ذخیره پاسخ‌ها در SharedPreferences...');
        final saved = await _localStorage.saveResponses(_userId!, _responses);
        if (saved) {
          debugPrint('✅ همه پاسخ‌ها در SharedPreferences ذخیره شدند');

          // بررسی مجدد برای اطمینان
          final verifyResponses = await _localStorage.getResponses(_userId!);
          debugPrint(
            'تأیید: ${verifyResponses.length} پاسخ در SharedPreferences موجود است',
          );
        } else {
          debugPrint('⚠️ خطا در ذخیره پاسخ‌ها');
        }
      } else {
        debugPrint('⚠️ هشدار: userId یا responses خالی است');
        debugPrint('  userId: $_userId');
        debugPrint('  responses count: ${_responses.length}');
      }

      // نمایش صفحه تولید برنامه
      if (mounted) {
        debugPrint('نمایش دیالوگ تولید برنامه...');
        debugPrint(
          'ارسال ${_responses.length} پاسخ و ${_questions.length} سوال به AI',
        );
        _showWorkoutGenerationDialog();
      }
    } catch (e, stackTrace) {
      debugPrint('❌ خطا در تکمیل پرسشنامه: $e');
      debugPrint('Stack trace: $stackTrace');
      _showError('خطا در تکمیل پرسشنامه: $e');
    }
  }

  /// نمایش دیالوگ تولید برنامه توسط جیم‌آی
  void _showWorkoutGenerationDialog() {
    if (_isGenerationDialogOpen) {
      return;
    }
    _isGenerationDialogOpen = true;
    debugPrint('نمایش دیالوگ تولید برنامه...');
    WidgetSafetyUtils.safeShowDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _WorkoutGenerationDialog(
        questions: _questions,
        responses: _responses,
        onComplete: (program) async {
          debugPrint('برنامه تولید شد: ${program?.name}');
          WidgetSafetyUtils.safePop(context); // بستن دیالوگ
          if (program != null) {
            await _navigateToWorkoutBuilder(program);
          } else {
            if (!mounted) return;
            _showError(
              'متاسفانه امکان ساخت برنامه نبود. لطفاً بعداً دوباره تلاش کنید یا با مربی تماس بگیرید.',
            );
          }
          // اجازه نمایش مجدد در دفعات بعدی
          _isGenerationDialogOpen = false;
        },
      ),
    );
  }

  /// انتقال به صفحه Workout Builder
  Future<void> _navigateToWorkoutBuilder(WorkoutProgram program) async {
    try {
      debugPrint('شروع ذخیره برنامه در دیتابیس...');

      final aiTrainerId = await AITrainerService.ensureAITrainerExists();
      debugPrint('شناسه AI Trainer: $aiTrainerId');

      program.isSelfServiceAi = true;

      final programService = WorkoutProgramService();
      final savedProgram = await programService.createProgram(
        program,
        trainerId: aiTrainerId,
        autoSend: true,
      );
      debugPrint('برنامه با موفقیت ذخیره شد: ${savedProgram.name}');

      await programService.sendProgram(savedProgram.id);
      await ActiveProgramService().setActiveProgram(savedProgram.id);
      debugPrint('برنامه فعال شد: ${savedProgram.id}');

      if (_userId != null) {
        await _localStorage.clearResponses(_userId!);
        debugPrint('پاسخ‌های پرسشنامه از SharedPreferences پاک شدند');
      }

      if (mounted) {
        WidgetSafetyUtils.safeShowSnackBar(
          context,
          'برنامه تمرینی شما آماده شد — از «تمرین امروز» شروع کن! 🎉',
          backgroundColor: Colors.green,
        );

        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/workout-today', (route) => route.isFirst);
      }
    } catch (e, stackTrace) {
      debugPrint('خطا در ذخیره برنامه: $e');
      debugPrint('Stack trace: $stackTrace');
      if (mounted) {
        _showError('خطا در ذخیره برنامه: $e');
      }
    }
  }

  double get _progress {
    if (_questions.isEmpty) return 0;
    return (_currentQuestionIndex + 1) / _questions.length;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    if (_isLoading) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: t.bg,
          body: Center(
            child: CircularProgressIndicator(
              color: t.accent,
              strokeWidth: 2.5,
            ),
          ),
        ),
      );
    }

    if (_questions.isEmpty) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: t.bg,
          appBar: AppBar(
            backgroundColor: t.bg,
            foregroundColor: t.textPrimary,
            elevation: 0,
            scrolledUnderElevation: 0,
            title: Text(
              'پرسشنامه برنامه تمرینی',
              style: GymTypography.heading.copyWith(color: t.textPrimary),
            ),
          ),
          body: Center(
            child: Text(
              'سوالی یافت نشد',
              style: GymTypography.body.copyWith(color: t.textSecondary),
            ),
          ),
        ),
      );
    }

    final isLast = _currentQuestionIndex == _questions.length - 1;
    final stepText = GymNumbers.digits(
      'سوال ${_currentQuestionIndex + 1} از ${_questions.length}',
    );
    final pctText = GymNumbers.digits('${(_progress * 100).toInt()}٪');

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: t.bg,
          appBar: AppBar(
            backgroundColor: t.bg,
            foregroundColor: t.textPrimary,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            title: Text(
              'پرسشنامه برنامه تمرینی',
              style: GymTypography.heading.copyWith(color: t.textPrimary),
            ),
            leading: IconButton(
              icon: Icon(LucideIcons.x, color: t.textPrimary, size: 22),
              tooltip: 'بستن',
              onPressed: () => WidgetSafetyUtils.safePop(context),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            stepText,
                            style: GymTypography.meta.copyWith(
                              color: t.textSecondary,
                            ),
                          ),
                          Text(
                            pctText,
                            style: GymTypography.metaStrong.copyWith(
                              color: t.inkAccent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: _progress,
                          minHeight: 5,
                          backgroundColor: t.neutralFill,
                          valueColor: AlwaysStoppedAnimation<Color>(t.accent),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (index) {
                      SafeSetState.call(this, () {
                        _currentQuestionIndex = index;
                      });
                    },
                    itemCount: _questions.length,
                    itemBuilder: (context, index) {
                      final question = _questions[index];
                      final response = _responses[question.id];

                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                        child: QuestionWidget(
                          question: question,
                          initialAnswer: _getInitialAnswer(question, response),
                          onAnswerChanged: (answer) =>
                              _updateLocalResponse(question, answer),
                        ),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: t.bg,
                    border: Border(top: BorderSide(color: t.borderSubtle)),
                  ),
                  child: Row(
                    children: [
                      if (_currentQuestionIndex > 0) ...[
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              onPressed: _previousQuestion,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: t.textPrimary,
                                side: BorderSide(color: t.border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                textStyle: GymTypography.control,
                              ),
                              child: const Text('قبلی'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _nextQuestion,
                            style: FilledButton.styleFrom(
                              backgroundColor: t.accent,
                              foregroundColor: t.onAccent,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              textStyle: GymTypography.control,
                            ),
                            icon: isLast
                                ? const Icon(LucideIcons.sparkles, size: 17)
                                : const SizedBox.shrink(),
                            label: Text(
                              isLast ? 'ساخت برنامه تمرینی' : 'بعدی',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  dynamic _getInitialAnswer(
    WorkoutQuestion question,
    WorkoutQuestionResponse? response,
  ) {
    if (response == null) return null;

    switch (question.questionType) {
      case QuestionType.singleChoice:
        return response.answerText;
      case QuestionType.multipleChoice:
        return response.answerChoices;
      case QuestionType.text:
        return response.answerText;
      case QuestionType.number:
        return response.answerNumber;
      case QuestionType.slider:
        return response.answerNumber;
    }
  }
}

/// دیالوگ تولید برنامه توسط جیم‌آی
class _WorkoutGenerationDialog extends StatefulWidget {
  const _WorkoutGenerationDialog({
    required this.questions,
    required this.responses,
    required this.onComplete,
  });
  final List<WorkoutQuestion> questions;
  final Map<String, WorkoutQuestionResponse> responses;
  final void Function(WorkoutProgram?) onComplete;

  @override
  State<_WorkoutGenerationDialog> createState() =>
      _WorkoutGenerationDialogState();
}

class _WorkoutGenerationDialogState extends State<_WorkoutGenerationDialog> {
  bool _isGenerating = true;
  String _statusMessage = 'جیم‌آی در حال تحلیل اطلاعات شما...';
  WorkoutProgram? _generatedProgram;

  @override
  void initState() {
    super.initState();
    _generateWorkout();
  }

  Future<void> _generateWorkout() async {
    try {
      SafeSetState.call(this, () {
        _statusMessage = 'جیم‌آی در حال تحلیل اطلاعات شما...';
      });

      await Future<void>.delayed(const Duration(seconds: 2));

      SafeSetState.call(this, () {
        _statusMessage = 'طراحی برنامه تمرینی شخصی‌سازی شده...';
      });

      await Future<void>.delayed(const Duration(seconds: 2));

      SafeSetState.call(this, () {
        _statusMessage = 'بهینه‌سازی حرکات و ست‌ها...';
      });

      // تولید برنامه توسط AI
      debugPrint('\n========================================');
      debugPrint('=== شروع تولید برنامه توسط AI ===');
      debugPrint('========================================');
      debugPrint('تعداد پاسخ‌های ارسالی: ${widget.responses.length}');
      debugPrint('تعداد سوالات ارسالی: ${widget.questions.length}');

      // لاگ کردن پاسخ‌های ارسالی
      debugPrint('\n--- پاسخ‌های ارسالی به AI ---');
      for (final entry in widget.responses.entries) {
        final response = entry.value;
        debugPrint('  سوال ID: ${entry.key}');
        if (response.answerText != null && response.answerText!.isNotEmpty) {
          debugPrint('    پاسخ متن: ${response.answerText}');
        }
        if (response.answerNumber != null) {
          debugPrint('    پاسخ عدد: ${response.answerNumber}');
        }
        if (response.answerChoices != null &&
            response.answerChoices!.isNotEmpty) {
          debugPrint(
            '    پاسخ انتخاب‌ها: ${response.answerChoices!.join(", ")}',
          );
        }
      }

      final program = await AIWorkoutGeneratorService().generateWorkoutProgram(
        responses: widget.responses,
        questions: widget.questions,
      );

      debugPrint('\n--- نتیجه تولید برنامه ---');
      debugPrint('برنامه تولید شد: ${program?.name ?? "null"}');
      if (program != null) {
        debugPrint('✅ برنامه با موفقیت تولید شد و آماده ذخیره است');
        debugPrint('  - نام: ${program.name}');
        debugPrint('  - تعداد جلسات: ${program.sessions.length}');
      } else {
        debugPrint('❌ خطا: برنامه تولید نشد');
      }
      debugPrint('========================================\n');

      await Future<void>.delayed(const Duration(seconds: 1));

      // ذخیره برنامه در متغیر محلی
      _generatedProgram = program;

      SafeSetState.call(this, () {
        _isGenerating = false;
        _statusMessage = program != null
            ? 'برنامه تمرینی شما آماده است.'
            : gymAiModelsUnavailableMessage;
      });

      // فراخوانی callback
      if (program != null) {
        debugPrint('فراخوانی callback با برنامه: ${program.name}');
        // اطمینان از اینکه callback فقط یکبار فراخوانی می‌شود
        if (mounted) {
          widget.onComplete(program);
        }
      } else {
        debugPrint('فراخوانی callback با null');
        if (mounted) {
          widget.onComplete(null);
        }
      }
    } catch (e) {
      debugPrint('خطا در تولید برنامه: $e');
      SafeSetState.call(this, () {
        _isGenerating = false;
        _statusMessage = GymErrorCopy.from(e);
      });

      // فراخوانی callback با null
      debugPrint('فراخوانی callback با null (خطا)');
      if (mounted) {
        widget.onComplete(null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: t.border),
      ),
      backgroundColor: t.surface,
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.accentSoft,
                border: Border.all(color: t.accentBorder),
              ),
              child: Icon(
                LucideIcons.sparkles,
                color: t.inkAccent,
                size: 26,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              _isGenerating ? 'در حال طراحی برنامه' : 'نتیجه طراحی برنامه',
              style: GymTypography.heading.copyWith(color: t.textPrimary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              _statusMessage,
              style: GymTypography.body.copyWith(color: t.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (_isGenerating) ...[
              SizedBox(
                width: 30,
                height: 30,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: t.accent,
                ),
              ),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => widget.onComplete(null),
                    style: TextButton.styleFrom(
                      foregroundColor: t.textSecondary,
                      textStyle: GymTypography.control,
                    ),
                    child: const Text('بستن'),
                  ),
                  if (_generatedProgram != null) ...[
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => widget.onComplete(_generatedProgram),
                      style: FilledButton.styleFrom(
                        backgroundColor: t.accent,
                        foregroundColor: t.onAccent,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: GymTypography.control,
                      ),
                      child: const Text('مشاهده برنامه'),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
