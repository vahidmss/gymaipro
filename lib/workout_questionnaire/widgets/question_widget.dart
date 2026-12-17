import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/workout_questionnaire/models/workout_questionnaire_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class QuestionWidget extends StatefulWidget {
  const QuestionWidget({
    required this.question,
    required this.onAnswerChanged,
    super.key,
    this.initialAnswer,
  });

  final WorkoutQuestion question;
  final dynamic initialAnswer;
  final void Function(dynamic) onAnswerChanged;

  @override
  State<QuestionWidget> createState() => _QuestionWidgetState();
}

class _QuestionWidgetState extends State<QuestionWidget> {
  String? _answerText;
  double? _answerNumber;
  List<String> _answerChoices = <String>[];
  Timer? _debounceTimer;
  TextEditingController? _textController;

  @override
  void initState() {
    super.initState();
    switch (widget.question.questionType) {
      case QuestionType.text:
        _answerText = widget.initialAnswer?.toString();
        _textController = TextEditingController(text: _answerText ?? '');
      case QuestionType.singleChoice:
        _answerText = widget.initialAnswer?.toString();
      case QuestionType.number:
      case QuestionType.slider:
        _answerNumber = switch (widget.initialAnswer) {
          final num n => n.toDouble(),
          _ => null,
        };
      case QuestionType.multipleChoice:
        if (widget.initialAnswer is List) {
          _answerChoices = List<String>.from(widget.initialAnswer as List);
        }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _textController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.question.questionText,
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          const SizedBox(height: 16),
          Expanded(child: _buildQuestionContent(t)),
        ],
      ),
    );
  }

  Widget _buildQuestionContent(GymTokens t) {
    switch (widget.question.questionType) {
      case QuestionType.singleChoice:
        return _buildSingleChoice(t);
      case QuestionType.multipleChoice:
        return _buildMultipleChoice(t);
      case QuestionType.text:
        return _buildTextInput(t);
      case QuestionType.number:
        return _buildNumberInput(t);
      case QuestionType.slider:
        return _buildSlider(t);
    }
  }

  Widget _buildSingleChoice(GymTokens t) {
    final options = _getOptions();

    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: options.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final option = options[index];
        final isSelected = _answerText == option;

        return Material(
          color: isSelected ? t.accentSoft : t.neutralFill,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () {
              setState(() {
                _answerText = option;
              });
              widget.onAnswerChanged(_answerText);
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? t.accent : t.borderSubtle,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? t.accent : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? t.accent : t.border,
                        width: 1.5,
                      ),
                    ),
                    child: isSelected
                        ? Icon(LucideIcons.check, size: 12, color: t.onAccent)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      option,
                      style: (isSelected
                              ? GymTypography.bodyStrong
                              : GymTypography.body)
                          .copyWith(color: t.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMultipleChoice(GymTokens t) {
    final options = _getOptions();
    final selectedOptions = List<String>.from(_answerChoices);

    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: options.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final option = options[index];
        final isSelected = selectedOptions.contains(option);

        return Material(
          color: isSelected ? t.accentSoft : t.neutralFill,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () {
              setState(() {
                if (isSelected) {
                  selectedOptions.remove(option);
                } else {
                  selectedOptions.add(option);
                }
                _answerChoices = List<String>.from(selectedOptions);
              });
              widget.onAnswerChanged(_answerChoices);
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? t.accent : t.borderSubtle,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(5),
                      color: isSelected ? t.accent : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? t.accent : t.border,
                        width: 1.5,
                      ),
                    ),
                    child: isSelected
                        ? Icon(LucideIcons.check, size: 12, color: t.onAccent)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      option,
                      style: (isSelected
                              ? GymTypography.bodyStrong
                              : GymTypography.body)
                          .copyWith(color: t.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextInput(GymTokens t) {
    _textController ??= TextEditingController(text: _answerText ?? '');

    return TextField(
      controller: _textController,
      onChanged: (value) {
        _answerText = value;
        _debounceTimer?.cancel();
        _debounceTimer = Timer(const Duration(milliseconds: 500), () {
          widget.onAnswerChanged(_answerText);
        });
      },
      style: GymTypography.body.copyWith(color: t.textPrimary),
      textDirection: TextDirection.rtl,
      decoration: InputDecoration(
        hintText: 'پاسخ خود را وارد کنید...',
        hintStyle: GymTypography.body.copyWith(color: t.textTertiary),
        filled: true,
        fillColor: t.neutralFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: t.accent, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      maxLines: 3,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) {
        FocusScope.of(context).unfocus();
      },
    );
  }

  Widget _buildNumberInput(GymTokens t) {
    final Map<String, dynamic>? opts = widget.question.options is Map
        ? Map<String, dynamic>.from(widget.question.options as Map)
        : null;
    final int min = (opts?['min'] as num?)?.toInt() ?? 0;
    final int max = (opts?['max'] as num?)?.toInt() ?? 100;
    final currentVal = (_answerNumber ?? min.toDouble()).toInt();

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          GymNumbers.digits('$currentVal'),
          style: GymTypography.kpiHero.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _buildStepperButton(
                t: t,
                icon: LucideIcons.minus,
                onPressed: () {
                  if (currentVal > min) {
                    setState(() {
                      _answerNumber = (currentVal - 1).toDouble();
                    });
                    widget.onAnswerChanged(_answerNumber);
                  }
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStepperButton(
                t: t,
                icon: LucideIcons.plus,
                isPrimary: true,
                onPressed: () {
                  if (currentVal < max) {
                    setState(() {
                      _answerNumber = (currentVal + 1).toDouble();
                    });
                    widget.onAnswerChanged(_answerNumber);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: t.accent,
            inactiveTrackColor: t.neutralFill,
            thumbColor: t.accent,
            overlayColor: t.accentSoft,
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
          ),
          child: Slider(
            value: (_answerNumber ?? min.toDouble()).clamp(
              min.toDouble(),
              max.toDouble(),
            ),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max > min ? max - min : 1,
            onChanged: (value) {
              setState(() {
                _answerNumber = value;
              });
              widget.onAnswerChanged(_answerNumber);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSlider(GymTokens t) {
    final Map<String, dynamic>? opts = widget.question.options is Map
        ? Map<String, dynamic>.from(widget.question.options as Map)
        : null;
    final int min = (opts?['min'] as num?)?.toInt() ?? 0;
    final int max = (opts?['max'] as num?)?.toInt() ?? 100;
    final currentVal = (_answerNumber ?? min.toDouble()).toInt();

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          GymNumbers.digits('$currentVal'),
          style: GymTypography.kpiHero.copyWith(color: t.textPrimary),
        ),
        const SizedBox(height: 20),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: t.accent,
            inactiveTrackColor: t.neutralFill,
            thumbColor: t.accent,
            overlayColor: t.accentSoft,
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
          ),
          child: Slider(
            value: (_answerNumber ?? min.toDouble()).clamp(
              min.toDouble(),
              max.toDouble(),
            ),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max > min ? max - min : 1,
            onChanged: (value) {
              setState(() {
                _answerNumber = value;
              });
              widget.onAnswerChanged(_answerNumber);
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              GymNumbers.digits('$min'),
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
            Text(
              GymNumbers.digits('$max'),
              style: GymTypography.meta.copyWith(color: t.textSecondary),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepperButton({
    required GymTokens t,
    required IconData icon,
    required VoidCallback onPressed,
    bool isPrimary = false,
  }) {
    return SizedBox(
      height: 46,
      child: Material(
        color: isPrimary ? t.accent : t.neutralFill,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isPrimary ? t.accent : t.border,
              ),
            ),
            child: Icon(
              icon,
              color: isPrimary ? t.onAccent : t.textPrimary,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }

  List<String> _getOptions() {
    final options = widget.question.options;
    if (options == null) return [];
    if (options is List) {
      return List<String>.from(options);
    }
    return [];
  }
}
