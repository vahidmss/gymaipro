import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/auth/services/auth_service.dart' as auth_backend;
import 'package:gymaipro/auth/services/auth_state_service.dart';
import 'package:gymaipro/auth/widgets/profile_completion_widgets.dart';
import 'package:gymaipro/core/app_navigator.dart';
import 'package:gymaipro/core/backend_client.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/dashboard/services/dashboard_cache_service.dart';
import 'package:gymaipro/dashboard/services/dashboard_profile_mapper.dart';
import 'package:gymaipro/design_system/components/gym_progress_bar.dart';
import 'package:gymaipro/design_system/icons/gym_icons.dart';
import 'package:gymaipro/design_system/layout/reading_column.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_spacing.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/profile/repositories/profile_repository.dart';
import 'package:gymaipro/services/connectivity_service.dart';
import 'package:gymaipro/services/referral_service.dart';
import 'package:gymaipro/services/simple_profile_service.dart';
import 'package:gymaipro/services/weekly_weight_service.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

class ProfileCompletionScreen extends StatefulWidget {
  const ProfileCompletionScreen({
    required this.phoneNumber,
    required this.username,
    super.key,
  });

  final String phoneNumber;
  final String username;

  @override
  State<ProfileCompletionScreen> createState() =>
      _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  static const int _totalSteps = 6;

  int _currentStep = 0;
  final PageController _pageController = PageController();

  // Step 1: Name and referral code
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _referralCodeController = TextEditingController();
  final _formKey1 = GlobalKey<FormState>();
  final _firstNameFocusNode = FocusNode();
  final _lastNameFocusNode = FocusNode();
  final _referralCodeFocusNode = FocusNode();
  String? _firstNameError;
  String? _lastNameError;

  // Referral code validation
  bool _isCheckingReferral = false;
  String? _referrerFirstName;
  String? _referrerLastName;
  String? _referralCodeError;

  // Step 2: Gender
  String? _selectedGender;

  // Step 3: Date of birth (Persian)
  int? _selectedYear;
  int? _selectedMonth;
  int? _selectedDay;

  // Step 4: Height
  final _heightController = TextEditingController();
  final _formKey4 = GlobalKey<FormState>();
  final _heightFocusNode = FocusNode();
  String? _heightError;

  // Step 5: Weight
  final _weightController = TextEditingController();
  final _formKey5 = GlobalKey<FormState>();
  final _weightFocusNode = FocusNode();
  String? _weightError;

  // Step 6: Activity Level
  String? _selectedActivityLevel;

  final bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _firstNameController.addListener(_clearFirstNameError);
    _lastNameController.addListener(_clearLastNameError);
    _heightController.addListener(_clearHeightError);
    _weightController.addListener(_clearWeightError);
    _referralCodeController.addListener(_clearReferralCodeInfo);
  }

  void _clearFirstNameError() {
    if (_firstNameError != null) {
      setState(() => _firstNameError = null);
    }
  }

  void _clearLastNameError() {
    if (_lastNameError != null) {
      setState(() => _lastNameError = null);
    }
  }

  void _clearHeightError() {
    if (_heightError != null) {
      setState(() => _heightError = null);
    }
  }

  void _clearWeightError() {
    if (_weightError != null) {
      setState(() => _weightError = null);
    }
  }

  void _clearReferralCodeInfo() {
    setState(() {
      if (_referrerFirstName != null ||
          _referrerLastName != null ||
          _referralCodeError != null) {
        _referrerFirstName = null;
        _referrerLastName = null;
        _referralCodeError = null;
      }
    });
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _referralCodeController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _firstNameFocusNode.dispose();
    _lastNameFocusNode.dispose();
    _referralCodeFocusNode.dispose();
    _heightFocusNode.dispose();
    _weightFocusNode.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 0) {
      final firstName = _firstNameController.text.trim();
      final lastName = _lastNameController.text.trim();

      if (firstName.isEmpty) {
        _firstNameFocusNode.requestFocus();
        setState(() {
          _firstNameError = 'لطفاً نام خود را وارد کنید';
        });
      } else if (lastName.isEmpty) {
        _lastNameFocusNode.requestFocus();
        setState(() {
          _lastNameError = 'لطفاً نام خانوادگی خود را وارد کنید';
        });
      } else {
        _goToStep(1);
      }
    } else if (_currentStep == 1) {
      if (_selectedGender != null) {
        _goToStep(2);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لطفاً جنسیت خود را انتخاب کنید')),
        );
      }
    } else if (_currentStep == 2) {
      if (_selectedYear != null &&
          _selectedMonth != null &&
          _selectedDay != null) {
        _goToStep(3);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('لطفاً تاریخ تولد خود را انتخاب کنید')),
        );
      }
    } else if (_currentStep == 3) {
      final raw = _heightController.text.trim();
      final height = double.tryParse(raw);
      if (raw.isEmpty) {
        _heightFocusNode.requestFocus();
        setState(() {
          _heightError = 'لطفاً قد خود را وارد کنید';
        });
      } else if (height == null || height < 50 || height > 250) {
        _heightFocusNode.requestFocus();
        setState(() {
          _heightError =
              'قد باید بین ${GymNumbers.digits(50)} تا ${GymNumbers.digits(250)} سانتی‌متر باشد';
        });
      } else {
        _goToStep(4);
      }
    } else if (_currentStep == 4) {
      final raw = _weightController.text.trim();
      final weight = double.tryParse(raw);
      if (raw.isEmpty) {
        _weightFocusNode.requestFocus();
        setState(() {
          _weightError = 'لطفاً وزن خود را وارد کنید';
        });
      } else if (weight == null || weight < 20 || weight > 300) {
        _weightFocusNode.requestFocus();
        setState(() {
          _weightError =
              'وزن باید بین ${GymNumbers.digits(20)} تا ${GymNumbers.digits(300)} کیلوگرم باشد';
        });
      } else {
        _goToStep(5);
      }
    } else if (_currentStep == 5) {
      if (_selectedActivityLevel != null) {
        _completeRegistration();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('لطفاً میزان فعالیت خود را انتخاب کنید'),
          ),
        );
      }
    }
  }

  void _goToStep(int step) {
    final nextStepNeedsKeyboard = step == 0 || step == 3 || step == 4;
    final duration = GymMotion.durationOf(
      context,
      GymMotion.emphasizedDuration,
    );

    setState(() {
      _currentStep = step;
    });

    if (duration == Duration.zero) {
      _pageController.jumpToPage(step);
    } else {
      _pageController.animateToPage(
        step,
        duration: duration,
        curve: GymMotion.curveOf(context),
      );
    }

    if (!nextStepNeedsKeyboard) {
      Future.delayed(const Duration(milliseconds: 220), () {
        if (mounted && _currentStep == step) {
          FocusScope.of(context).unfocus();
        }
      });
    }
  }

  Future<void> _completeRegistration() async {
    if (_selectedActivityLevel == null) return;

    FocusScope.of(context).unfocus();

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (context) => RegistrationLoadingScreen(
            phoneNumber: widget.phoneNumber,
            username: widget.username,
            firstName: _firstNameController.text.trim(),
            lastName: _lastNameController.text.trim(),
            gender: _selectedGender!,
            birthYear: _selectedYear!,
            birthMonth: _selectedMonth!,
            birthDay: _selectedDay!,
            height: _heightController.text.trim(),
            weight: _weightController.text.trim(),
            activityLevel: _selectedActivityLevel!,
            referralCode: _referrerFirstName != null
                ? _referralCodeController.text.trim()
                : '',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Scaffold(
      backgroundColor: t.bg,
      // ui-health: keyboard-inset-ok — PageView steps + manual scroll per step
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: t.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'راه‌اندازی پروفایل',
          style: GymTypography.heading.copyWith(color: t.textPrimary),
        ),
        leading: IconButton(
          tooltip: 'بازگشت',
          icon: Icon(GymIcons.back, color: t.textPrimary, size: 22),
          onPressed: () {
            if (_currentStep > 0) {
              _goToStep(_currentStep - 1);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: SafeArea(
          child: Column(
            children: [
              _buildProgressIndicator(t),
              Expanded(
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildNameStep(t),
                    _buildGenderStep(t),
                    _buildBirthDateStep(t),
                    _buildHeightStep(t),
                    _buildWeightStep(t),
                    _buildActivityLevelStep(t),
                  ],
                ),
              ),
              _buildNavigationButtons(t),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressIndicator(GymTokens t) {
    final stepNumber = GymNumbers.integer(_currentStep + 1);
    final totalNumber = GymNumbers.integer(_totalSteps);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        GymSpacing.xxl,
        GymSpacing.xs,
        GymSpacing.xxl,
        GymSpacing.sm,
      ),
      child: ReadingColumn(
        maxWidth: 440,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GymProgressBar(
              value: (_currentStep + 1) / _totalSteps,
              height: 4,
              color: t.accent,
              backgroundColor: t.neutralFill,
            ),
            const SizedBox(height: GymSpacing.sm),
            Text(
              'گام $stepNumber از $totalNumber',
              style: GymTypography.meta.tabular.copyWith(
                color: t.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationButtons(GymTokens t) {
    return Container(
      decoration: BoxDecoration(
        color: t.bg,
        border: Border(top: BorderSide(color: t.borderSubtle)),
      ),
      padding: const EdgeInsets.fromLTRB(
        GymSpacing.xxl,
        GymSpacing.md,
        GymSpacing.xxl,
        GymSpacing.lg,
      ),
      child: ReadingColumn(
        maxWidth: 440,
        child: Row(
          children: [
            if (_currentStep > 0) ...[
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton(
                    onPressed: _isLoading
                        ? null
                        : () => _goToStep(_currentStep - 1),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: t.textPrimary,
                      side: BorderSide(color: t.border),
                      shape: const RoundedRectangleBorder(
                        borderRadius: GymRadius.radiusSm,
                      ),
                    ),
                    child: Text(
                      'قبلی',
                      style: GymTypography.control.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: GymSpacing.md),
            ],
            Expanded(
              flex: _currentStep == 0 ? 1 : 2,
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: _isLoading ? null : _nextStep,
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accent,
                    disabledBackgroundColor: t.accent.withValues(alpha: 0.45),
                    foregroundColor: t.onAccent,
                    elevation: 0,
                    shadowColor: Colors.transparent,
                    shape: const RoundedRectangleBorder(
                      borderRadius: GymRadius.radiusSm,
                    ),
                  ),
                  child: _isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              t.onAccent,
                            ),
                          ),
                        )
                      : Text(
                          _currentStep == _totalSteps - 1
                              ? 'تکمیل ثبت‌نام'
                              : 'ادامه',
                          style: GymTypography.control.copyWith(
                            color: t.onAccent,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNameStep(GymTokens t) {
    return ProfileCardWrapper(
      child: Form(
        key: _formKey1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStepHeader(
              t,
              'نام و نام خانوادگی',
              'نام خود را وارد کنید تا برنامه‌ها شخصی‌سازی شوند.',
            ),
            const SizedBox(height: GymSpacing.xxl),
            _buildTextField(
              t: t,
              controller: _firstNameController,
              focusNode: _firstNameFocusNode,
              label: 'نام',
              hint: 'نام خود را وارد کنید',
              icon: LucideIcons.user,
              errorText: _firstNameError,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => _lastNameFocusNode.requestFocus(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  setState(
                    () => _firstNameError = 'لطفاً نام خود را وارد کنید',
                  );
                  return _firstNameError;
                }
                return null;
              },
            ),
            const SizedBox(height: GymSpacing.lg),
            _buildTextField(
              t: t,
              controller: _lastNameController,
              focusNode: _lastNameFocusNode,
              label: 'نام خانوادگی',
              hint: 'نام خانوادگی خود را وارد کنید',
              icon: LucideIcons.user,
              errorText: _lastNameError,
              textInputAction: TextInputAction.next,
              onFieldSubmitted: (_) => _referralCodeFocusNode.requestFocus(),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  setState(
                    () =>
                        _lastNameError = 'لطفاً نام خانوادگی خود را وارد کنید',
                  );
                  return _lastNameError;
                }
                return null;
              },
            ),
            const SizedBox(height: GymSpacing.lg),
            _buildReferralCodeField(t),
            if (_referrerFirstName != null && _referrerLastName != null)
              Padding(
                padding: const EdgeInsets.only(top: GymSpacing.sm),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.circleCheck,
                      color: t.success.fg,
                      size: 16,
                    ),
                    const SizedBox(width: GymSpacing.xs + 2),
                    Expanded(
                      child: Text(
                        'معرف شما: $_referrerFirstName $_referrerLastName',
                        style: GymTypography.meta.copyWith(color: t.success.fg),
                      ),
                    ),
                  ],
                ),
              ),
            if (_referralCodeError != null)
              Padding(
                padding: const EdgeInsets.only(top: GymSpacing.sm),
                child: Text(
                  _referralCodeError!,
                  style: GymTypography.meta.copyWith(color: t.danger.fg),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenderStep(GymTokens t) {
    return ProfileCardWrapper(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepHeader(
            t,
            'جنسیت',
            'برای محاسبه دقیق‌تر نیاز کالری و ساختار تمرین استفاده می‌شود.',
          ),
          const SizedBox(height: GymSpacing.xxl),
          GenderOption(
            value: 'male',
            label: 'مرد',
            icon: Icons.male_rounded,
            isSelected: _selectedGender == 'male',
            onTap: () => setState(() => _selectedGender = 'male'),
          ),
          const SizedBox(height: GymSpacing.md),
          GenderOption(
            value: 'female',
            label: 'زن',
            icon: Icons.female_rounded,
            isSelected: _selectedGender == 'female',
            onTap: () => setState(() => _selectedGender = 'female'),
          ),
        ],
      ),
    );
  }

  Widget _buildBirthDateStep(GymTokens t) {
    return ProfileCardWrapper(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepHeader(
            t,
            'تاریخ تولد',
            'تاریخ تولد شمسی خود را انتخاب کنید.',
          ),
          const SizedBox(height: GymSpacing.xxl),
          BirthDateTapField(
            selectedYear: _selectedYear,
            selectedMonth: _selectedMonth,
            selectedDay: _selectedDay,
            onDateSelected: (year, month, day) {
              setState(() {
                _selectedYear = year;
                _selectedMonth = month;
                _selectedDay = day;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeightStep(GymTokens t) {
    return ProfileCardWrapper(
      child: Form(
        key: _formKey4,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStepHeader(
              t,
              'قد',
              'قد خود را به سانتی‌متر وارد کنید.',
            ),
            const SizedBox(height: GymSpacing.xxl),
            _buildTextField(
              t: t,
              controller: _heightController,
              focusNode: _heightFocusNode,
              label: 'قد (سانتی‌متر)',
              hint: 'مثال: ${GymNumbers.digits(175)}',
              icon: LucideIcons.ruler,
              suffixText: 'سانتی‌متر',
              errorText: _heightError,
              isNumeric: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _nextStep(),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  setState(() => _heightError = 'لطفاً قد خود را وارد کنید');
                  return _heightError;
                }
                final height = double.tryParse(value.trim());
                if (height == null || height < 50 || height > 250) {
                  setState(
                    () => _heightError =
                        'قد باید بین ${GymNumbers.digits(50)} تا ${GymNumbers.digits(250)} سانتی‌متر باشد',
                  );
                  return _heightError;
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeightStep(GymTokens t) {
    return ProfileCardWrapper(
      child: Form(
        key: _formKey5,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStepHeader(
              t,
              'وزن فعلی',
              'وزن خود را به کیلوگرم وارد کنید.',
            ),
            const SizedBox(height: GymSpacing.xxl),
            _buildTextField(
              t: t,
              controller: _weightController,
              focusNode: _weightFocusNode,
              label: 'وزن (کیلوگرم)',
              hint: 'مثال: ${GymNumbers.decimal(70.5)}',
              icon: LucideIcons.scale,
              suffixText: 'کیلوگرم',
              errorText: _weightError,
              isNumeric: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _nextStep(),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp('[0-9.]')),
                LengthLimitingTextInputFormatter(6),
              ],
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  setState(() => _weightError = 'لطفاً وزن خود را وارد کنید');
                  return _weightError;
                }
                final weight = double.tryParse(value.trim());
                if (weight == null || weight < 20 || weight > 300) {
                  setState(
                    () => _weightError =
                        'وزن باید بین ${GymNumbers.digits(20)} تا ${GymNumbers.digits(300)} کیلوگرم باشد',
                  );
                  return _weightError;
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityLevelStep(GymTokens t) {
    return ProfileCardWrapper(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildStepHeader(
            t,
            'میزان فعالیت روزانه',
            'گزینه‌ای را انتخاب کنید که به سبک زندگی فعلی شما نزدیک‌تر است.',
          ),
          const SizedBox(height: GymSpacing.xxl),
          ActivityOption(
            value: 'sedentary',
            label: 'بی‌تحرک',
            description: 'کمتر از ${GymNumbers.digits(30)} دقیقه فعالیت در روز',
            icon: LucideIcons.armchair,
            isSelected: _selectedActivityLevel == 'sedentary',
            onTap: () => setState(() => _selectedActivityLevel = 'sedentary'),
          ),
          const SizedBox(height: GymSpacing.md),
          ActivityOption(
            value: 'light',
            label: 'کم',
            description:
                '${GymNumbers.digits(30)} دقیقه تا ${GymNumbers.digits(1)} ساعت فعالیت سبک در روز',
            icon: LucideIcons.footprints,
            isSelected: _selectedActivityLevel == 'light',
            onTap: () => setState(() => _selectedActivityLevel = 'light'),
          ),
          const SizedBox(height: GymSpacing.md),
          ActivityOption(
            value: 'moderate',
            label: 'متوسط',
            description:
                '${GymNumbers.digits(1)} تا ${GymNumbers.digits(2)} ساعت فعالیت متوسط در روز',
            icon: LucideIcons.activity,
            isSelected: _selectedActivityLevel == 'moderate',
            onTap: () => setState(() => _selectedActivityLevel = 'moderate'),
          ),
          const SizedBox(height: GymSpacing.md),
          ActivityOption(
            value: 'active',
            label: 'فعال',
            description:
                '${GymNumbers.digits(2)} تا ${GymNumbers.digits(3)} ساعت فعالیت شدید در روز',
            icon: LucideIcons.dumbbell,
            isSelected: _selectedActivityLevel == 'active',
            onTap: () => setState(() => _selectedActivityLevel = 'active'),
          ),
          const SizedBox(height: GymSpacing.md),
          ActivityOption(
            value: 'very_active',
            label: 'خیلی فعال',
            description:
                'بیش از ${GymNumbers.digits(3)} ساعت فعالیت شدید در روز',
            icon: LucideIcons.flame,
            isSelected: _selectedActivityLevel == 'very_active',
            onTap: () => setState(() => _selectedActivityLevel = 'very_active'),
          ),
        ],
      ),
    );
  }

  Widget _buildStepHeader(GymTokens t, String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GymTypography.heroDisplay.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: GymSpacing.sm),
        Text(
          subtitle,
          style: GymTypography.body.copyWith(color: t.textSecondary),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required GymTokens t,
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required String hint,
    required IconData icon,
    String? errorText,
    String? suffixText,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    void Function(String)? onFieldSubmitted,
    String? Function(String?)? validator,
    bool isNumeric = false,
    List<TextInputFormatter>? inputFormatters,
  }) {
    return GestureDetector(
      onTap: () {
        if (!focusNode.hasFocus) {
          focusNode.requestFocus();
        }
      },
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        style: (isNumeric ? GymTypography.body.tabular : GymTypography.body)
            .copyWith(color: t.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: GymTypography.meta.copyWith(color: t.textSecondary),
          floatingLabelStyle: GymTypography.metaStrong.copyWith(
            color: t.inkAccent,
          ),
          hintStyle: (isNumeric
                  ? GymTypography.body.tabular
                  : GymTypography.body)
              .copyWith(color: t.textTertiary),
          prefixIcon: Icon(icon, color: t.textSecondary, size: 20),
          suffixText: suffixText,
          suffixStyle: GymTypography.meta.copyWith(color: t.textSecondary),
          filled: true,
          fillColor: t.surface,
          enabledBorder: OutlineInputBorder(
            borderRadius: GymRadius.radiusSm,
            borderSide: BorderSide(color: t.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: GymRadius.radiusSm,
            borderSide: BorderSide(color: t.accent, width: 1.5),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: GymRadius.radiusSm,
            borderSide: BorderSide(color: t.danger.fg),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: GymRadius.radiusSm,
            borderSide: BorderSide(color: t.danger.fg, width: 1.5),
          ),
          errorText: errorText,
          errorStyle: GymTypography.meta.copyWith(color: t.danger.fg),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
        ),
        validator: validator,
        textInputAction: textInputAction,
        onFieldSubmitted: onFieldSubmitted,
      ),
    );
  }

  Widget _buildReferralCodeField(GymTokens t) {
    final canCheck =
        !_isCheckingReferral && _referralCodeController.text.trim().isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _buildTextField(
            t: t,
            controller: _referralCodeController,
            focusNode: _referralCodeFocusNode,
            label: 'کد معرف (اختیاری)',
            hint: 'در صورت داشتن کد معرف وارد کنید',
            icon: LucideIcons.gift,
            textInputAction: TextInputAction.done,
          ),
        ),
        const SizedBox(width: GymSpacing.sm),
        SizedBox(
          width: 96,
          height: 54,
          child: OutlinedButton(
            onPressed: canCheck ? _checkReferralCode : null,
            style: OutlinedButton.styleFrom(
              foregroundColor: t.inkAccent,
              disabledForegroundColor: t.textDisabled,
              side: BorderSide(
                color: canCheck ? t.accentBorder : t.borderSubtle,
              ),
              backgroundColor: canCheck ? t.accentSoft : t.neutralFill,
              shape: const RoundedRectangleBorder(
                borderRadius: GymRadius.radiusSm,
              ),
            ),
            child: _isCheckingReferral
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(t.inkAccent),
                    ),
                  )
                : Text(
                    'بررسی',
                    style: GymTypography.metaStrong.copyWith(
                      color: canCheck ? t.inkAccent : t.textDisabled,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Future<void> _checkReferralCode() async {
    final code = _referralCodeController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _referralCodeError = 'لطفاً کد معرف را وارد کنید';
        _referrerFirstName = null;
        _referrerLastName = null;
      });
      return;
    }

    setState(() {
      _isCheckingReferral = true;
      _referralCodeError = null;
      _referrerFirstName = null;
      _referrerLastName = null;
    });

    try {
      final response = await ProfileRepository.instance.fetchProfileByUsername(
        code,
      );

      if (!mounted) return;
      if (response == null) {
        setState(() {
          _referralCodeError = 'کد معرف معتبر نیست';
          _isCheckingReferral = false;
        });
        return;
      }

      final firstName = response['first_name'] as String?;
      final lastName = response['last_name'] as String?;

      if (firstName == null ||
          firstName.isEmpty ||
          lastName == null ||
          lastName.isEmpty) {
        setState(() {
          _referralCodeError = 'اطلاعات معرف کامل نیست';
          _isCheckingReferral = false;
        });
        return;
      }

      setState(() {
        _referrerFirstName = firstName;
        _referrerLastName = lastName;
        _referralCodeError = null;
        _isCheckingReferral = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _referralCodeError = GymErrorCopy.from(
          e,
          fallback: 'خطا در بررسی کد معرف؛ لطفاً دوباره تلاش کنید.',
        );
        _isCheckingReferral = false;
      });
    }
  }
}

/// صفحه وضعیت تکمیل ثبت‌نام (بدون چک‌مارک جعلی در حالت لودینگ/خطا).
class RegistrationLoadingScreen extends StatefulWidget {
  const RegistrationLoadingScreen({
    required this.phoneNumber,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.gender,
    required this.birthYear,
    required this.birthMonth,
    required this.birthDay,
    required this.height,
    required this.weight,
    required this.activityLevel,
    this.referralCode = '',
    super.key,
  });

  final String phoneNumber;
  final String username;
  final String firstName;
  final String lastName;
  final String gender;
  final int birthYear;
  final int birthMonth;
  final int birthDay;
  final String height;
  final String weight;
  final String activityLevel;
  final String referralCode;

  @override
  State<RegistrationLoadingScreen> createState() =>
      _RegistrationLoadingScreenState();
}

class _RegistrationLoadingScreenState extends State<RegistrationLoadingScreen> {
  static const Duration _pipelineTimeout = Duration(seconds: 40);
  static const Duration _authStepTimeout = Duration(seconds: 18);
  static const Duration _stallWatchdogDelay = Duration(seconds: 18);

  bool _isLoading = true;
  bool _isSuccess = false;
  bool _showRetryActions = false;
  bool _attemptInFlight = false;
  String? _errorMessage;
  Timer? _stallWatchdog;
  StreamSubscription<bool>? _connectivitySub;
  bool _autoRetryScheduled = false;

  String get _normalizedPhone =>
      auth_backend.AuthService().normalizePhoneNumber(widget.phoneNumber);

  @override
  void initState() {
    super.initState();
    _listenConnectivity();
    unawaited(_completeRegistration());
  }

  void _listenConnectivity() {
    _connectivitySub = ConnectivityService.instance.isConnectedStream.listen((
      online,
    ) {
      if (!online || !mounted || _isSuccess || _attemptInFlight) return;
      if (_isLoading || _showRetryActions) {
        _scheduleAutoRetryOnReconnect();
      }
    });
  }

  void _scheduleAutoRetryOnReconnect() {
    if (_autoRetryScheduled) return;
    _autoRetryScheduled = true;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      _autoRetryScheduled = false;
      if (!mounted || _isSuccess || _attemptInFlight) return;
      unawaited(_completeRegistration());
    });
  }

  void _armStallWatchdog() {
    _stallWatchdog?.cancel();
    _stallWatchdog = Timer(_stallWatchdogDelay, () {
      if (!mounted || !_isLoading || _isSuccess) return;
      unawaited(_handleStall());
    });
  }

  void _cancelStallWatchdog() {
    _stallWatchdog?.cancel();
    _stallWatchdog = null;
  }

  Future<void> _completeRegistration() async {
    if (_attemptInFlight || _isSuccess) return;
    _attemptInFlight = true;

    if (mounted) {
      setState(() {
        _isLoading = true;
        _isSuccess = false;
        _showRetryActions = false;
        _errorMessage = null;
      });
    }
    _armStallWatchdog();

    try {
      if (await _tryFinishIfAlreadyRegistered()) return;

      await _runRegistrationPipeline().timeout(_pipelineTimeout);
    } on TimeoutException {
      await _handleStall(
        message:
            'اتصال طولانی شد. اگر ثبت‌نام انجام شده، «ورود به اپ» را بزنید.',
      );
    } catch (e) {
      debugPrint('Error completing registration: $e');
      await _handleStall(
        message: GymErrorCopy.from(
          e,
          fallback: 'خطا در تکمیل ثبت‌نام. دوباره تلاش کنید یا وارد اپ شوید.',
        ),
      );
    } finally {
      _cancelStallWatchdog();
      _attemptInFlight = false;
    }
  }

  Future<void> _runRegistrationPipeline() async {
    final authService = auth_backend.AuthService();
    final normalizedPhone = _normalizedPhone;

    debugPrint('=== REGISTRATION LOADING: Starting registration ===');
    debugPrint('Phone: $normalizedPhone');
    debugPrint('Username: ${widget.username}');

    final session = await authService
        .signUpWithPhone(normalizedPhone, widget.username)
        .timeout(_authStepTimeout);

    if (session == null) {
      throw Exception('signUp returned null session');
    }

    debugPrint('=== REGISTRATION LOADING: Registration successful ===');

    await AuthStateService()
        .saveAuthState(session, phoneNumber: normalizedPhone)
        .timeout(const Duration(seconds: 8));

    final jalali = Jalali(widget.birthYear, widget.birthMonth, widget.birthDay);
    final gregorian = jalali.toGregorian();
    final birthDate = gregorian.toDateTime();

    final heightValue = double.tryParse(widget.height.trim());
    final weightValue = double.tryParse(widget.weight.trim());

    if (heightValue == null || weightValue == null) {
      throw Exception('invalid height/weight');
    }

    final updates = <String, dynamic>{
      'first_name': widget.firstName,
      'last_name': widget.lastName,
      'gender': widget.gender,
      'birth_date': birthDate.toIso8601String().split('T')[0],
      'height': heightValue,
      'weight': weightValue,
      'activity_level': widget.activityLevel,
    };

    final success = await _saveProfileCoreDataWithRetry(
      userId: session.user.id,
      normalizedPhone: normalizedPhone,
      updates: updates,
    );

    if (!success) {
      if (await _isRegistrationCompleteInDb(userId: session.user.id)) {
        await _finishSuccess(session, weightValue: weightValue);
        return;
      }
      throw Exception('profile save failed');
    }

    await _finishSuccess(session, weightValue: weightValue);
  }

  Future<bool> _tryFinishIfAlreadyRegistered() async {
    final authService = auth_backend.AuthService();
    final normalizedPhone = _normalizedPhone;

    Session? session = GymBackend.instance.client.auth.currentSession;
    if (session != null &&
        await _isRegistrationCompleteInDb(userId: session.user.id)) {
      await AuthStateService()
          .saveAuthState(session, phoneNumber: normalizedPhone)
          .timeout(const Duration(seconds: 8));
      await _finishSuccess(session);
      return true;
    }

    try {
      session = await authService
          .signInWithPhone(normalizedPhone)
          .timeout(_authStepTimeout);
      if (session != null &&
          await _isRegistrationCompleteInDb(userId: session.user.id)) {
        await AuthStateService()
            .saveAuthState(session, phoneNumber: normalizedPhone)
            .timeout(const Duration(seconds: 8));
        await _finishSuccess(session);
        return true;
      }
    } catch (e) {
      debugPrint('REGISTRATION recovery sign-in: $e');
    }

    final profileByPhone = await _fetchProfileByPhone(normalizedPhone);
    if (profileByPhone != null &&
        _rowIndicatesCompleteRegistration(profileByPhone)) {
      try {
        session = await authService
            .signInWithPhone(normalizedPhone)
            .timeout(_authStepTimeout);
        if (session != null) {
          await AuthStateService()
              .saveAuthState(session, phoneNumber: normalizedPhone)
              .timeout(const Duration(seconds: 8));
          await _finishSuccess(session);
          return true;
        }
      } catch (e) {
        debugPrint('REGISTRATION recovery by phone: $e');
      }
    }

    return false;
  }

  Future<Map<String, dynamic>?> _fetchProfileByPhone(String phone) async {
    try {
      return await GymBackend.instance.client
          .from('profiles')
          .select('id, username, first_name, last_name, height, weight')
          .eq('phone_number', phone)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('REGISTRATION fetch profile by phone: $e');
      return null;
    }
  }

  bool _rowIndicatesCompleteRegistration(Map<String, dynamic>? row) {
    if (row == null) return false;
    final username = row['username'] as String?;
    if (username == null || username.isEmpty || username.startsWith('user_')) {
      return false;
    }
    final firstName = row['first_name'] as String?;
    if (firstName == null || firstName.trim().isEmpty) return false;
    return row['height'] != null && row['weight'] != null;
  }

  Future<bool> _isRegistrationCompleteInDb({required String userId}) async {
    try {
      final row = await GymBackend.instance.client
          .from('profiles')
          .select('id, username, first_name, last_name, height, weight')
          .eq('id', userId)
          .maybeSingle()
          .timeout(const Duration(seconds: 8));
      return _rowIndicatesCompleteRegistration(row);
    } catch (e) {
      debugPrint('REGISTRATION profile completeness check: $e');
      return false;
    }
  }

  Future<void> _finishSuccess(Session session, {double? weightValue}) async {
    final parsedWeight =
        weightValue ?? double.tryParse(widget.weight.trim()) ?? 0;

    _runPostRegistrationTasks(
      userId: session.user.id,
      weightValue: parsedWeight,
    );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isSuccess = true;
      _showRetryActions = false;
      _errorMessage = null;
    });
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    SimpleProfileService.invalidateCache();
    DashboardCacheService().invalidateDashboard();
    try {
      final profile = await SimpleProfileService.getCurrentProfile();
      if (profile != null) {
        DashboardCacheService().setProfileData(
          DashboardProfileMapper.fromRaw(profile),
        );
      }
    } catch (e) {
      debugPrint('REGISTRATION: profile prefetch before main: $e');
    }

    if (!mounted) return;
    enterMainAppAfterAuth(context);
  }

  Future<void> _handleStall({String? message}) async {
    if (await _tryFinishIfAlreadyRegistered()) return;

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isSuccess = false;
      _showRetryActions = true;
      _errorMessage =
          message ??
          'اتصال قطع شد یا کند است. ثبت‌نام ممکن است انجام شده باشد.';
    });
  }

  Future<void> _onRetryPressed() async {
    await _completeRegistration();
  }

  Future<void> _onVerifyAndEnterApp() async {
    if (_attemptInFlight) return;
    _attemptInFlight = true;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _showRetryActions = false;
        _errorMessage = null;
      });
    }
    try {
      final recovered = await _tryFinishIfAlreadyRegistered();
      if (!recovered && mounted) {
        setState(() {
          _isLoading = false;
          _showRetryActions = true;
          _errorMessage =
              'هنوز نتوانستیم حساب را پیدا کنیم. اتصال را بررسی و دوباره تلاش کنید.';
        });
      }
    } finally {
      _attemptInFlight = false;
    }
  }

  Future<bool> _saveProfileCoreDataWithRetry({
    required String userId,
    required String normalizedPhone,
    required Map<String, dynamic> updates,
  }) async {
    final client = GymBackend.instance.client;
    final emailForAuth =
        '${normalizedPhone.replaceAll(RegExp(r'\D'), '')}@gym.ai';
    final cleanUpdates = Map<String, dynamic>.from(updates)
      ..['updated_at'] = DateTime.now().toUtc().toIso8601String();

    for (int attempt = 1; attempt <= 3; attempt++) {
      try {
        final updateResponse = await client
            .from('profiles')
            .update(cleanUpdates)
            .eq('id', userId)
            .select('id')
            .maybeSingle()
            .timeout(const Duration(seconds: 8));

        if (updateResponse != null) {
          SimpleProfileService.invalidateCache();
          return true;
        }

        final upsertPayload = <String, dynamic>{
          'id': userId,
          'username': widget.username,
          'phone_number': normalizedPhone,
          'email': emailForAuth,
          'role': 'athlete',
          ...cleanUpdates,
        };

        final upsertResponse = await client
            .from('profiles')
            .upsert(upsertPayload, onConflict: 'id')
            .select('id')
            .maybeSingle()
            .timeout(const Duration(seconds: 8));

        if (upsertResponse != null) {
          SimpleProfileService.invalidateCache();
          return true;
        }
      } catch (e) {
        debugPrint('⚠️ REGISTRATION: profile save attempt $attempt failed: $e');
      }

      if (attempt < 3) {
        await Future<void>.delayed(Duration(milliseconds: 350 * attempt));
      }
    }

    return false;
  }

  void _runPostRegistrationTasks({
    required String userId,
    required double weightValue,
  }) {
    unawaited(
      Future<void>(() async {
        try {
          await WeeklyWeightService.recordWeeklyWeight(userId, weightValue);
        } catch (e) {
          debugPrint('⚠️ Weekly weight post-task failed: $e');
        }
      }),
    );

    if (widget.referralCode.trim().isNotEmpty) {
      unawaited(
        Future<void>(() async {
          try {
            final referralService = ReferralService();
            final success = await referralService.registerReferral(
              referrerUsername: widget.referralCode.trim(),
              newUserId: userId,
            );
            if (success) {
              debugPrint('✅ Referral code registered: ${widget.referralCode}');
            } else {
              debugPrint(
                '⚠️ Failed to register referral code: ${widget.referralCode}',
              );
            }
          } catch (e) {
            debugPrint('⚠️ Error registering referral code: $e');
          }
        }),
      );
    }
  }

  @override
  void dispose() {
    _cancelStallWatchdog();
    _connectivitySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    Widget statusVisual;
    String title;
    String subtitle;
    Color subtitleColor = t.textSecondary;

    if (_isLoading) {
      statusVisual = SizedBox(
        width: 44,
        height: 44,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          color: t.accent,
        ),
      );
      title = 'در حال تکمیل ثبت‌نام...';
      subtitle = 'در حال ساخت حساب و ذخیره اطلاعات پروفایل شما هستیم.';
    } else if (_isSuccess) {
      statusVisual = Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: t.success.bg,
          shape: BoxShape.circle,
          border: Border.all(color: t.success.border),
        ),
        child: Icon(
          LucideIcons.circleCheck,
          color: t.success.fg,
          size: 36,
        ),
      );
      title = 'ثبت‌نام با موفقیت انجام شد';
      subtitle = 'در حال انتقال به صفحه اصلی...';
    } else {
      statusVisual = Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: t.danger.bg,
          shape: BoxShape.circle,
          border: Border.all(color: t.danger.border),
        ),
        child: Icon(
          LucideIcons.circleAlert,
          color: t.danger.fg,
          size: 36,
        ),
      );
      title = 'خطا در تکمیل ثبت‌نام';
      subtitle = _errorMessage ?? GymErrorCopy.defaultFallback;
      subtitleColor = t.danger.fg;
    }

    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(GymSpacing.xxl),
            child: ReadingColumn(
              maxWidth: 400,
              alignment: AlignmentDirectional.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  statusVisual,
                  const SizedBox(height: GymSpacing.xxl),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: GymTypography.heading.copyWith(color: t.textPrimary),
                  ),
                  const SizedBox(height: GymSpacing.sm),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: GymTypography.body.copyWith(color: subtitleColor),
                  ),
                  if (!_isLoading && !_isSuccess) ...[
                    const SizedBox(height: GymSpacing.xxl),
                    if (_showRetryActions) ...[
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _attemptInFlight
                              ? null
                              : _onVerifyAndEnterApp,
                          style: FilledButton.styleFrom(
                            backgroundColor: t.accent,
                            foregroundColor: t.onAccent,
                            elevation: 0,
                            shape: const RoundedRectangleBorder(
                              borderRadius: GymRadius.radiusSm,
                            ),
                          ),
                          child: Text(
                            'ورود به اپ',
                            style: GymTypography.control.copyWith(
                              color: t.onAccent,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: GymSpacing.md),
                    ],
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _attemptInFlight ? null : _onRetryPressed,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: t.inkAccent,
                          side: BorderSide(color: t.accentBorder),
                          shape: const RoundedRectangleBorder(
                            borderRadius: GymRadius.radiusSm,
                          ),
                        ),
                        child: Text(
                          'تلاش مجدد',
                          style: GymTypography.control.copyWith(
                            color: t.inkAccent,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
