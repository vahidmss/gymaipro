import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach_chat/domain/coach_chat_models.dart';
import 'package:gymaipro/features/coach_chat/presentation/cards/coach_chat_cards.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Message bubble styled on flat unified tokens — zero neon shadows, zero 3rd monospace font.
class CoachChatMessageBubble extends StatelessWidget {
  const CoachChatMessageBubble({required this.message, super.key});

  final CoachChatMessage message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isUser = message.role == CoachChatMessageRole.user;
    final textStyle = GymTypography.body.copyWith(
      color: isUser ? t.onAccent : t.textPrimary,
    );

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isUser ? 48 : 0,
          right: isUser ? 0 : 48,
          top: 4,
          bottom: 8,
        ),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? t.accent : t.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser ? null : Border.all(color: t.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text.rich(
              TextSpan(
                children: _parseInlineMarkdown(
                  message.isStreaming ? '${message.text} ▍' : message.text,
                  textStyle,
                ),
              ),
              textDirection: TextDirection.rtl,
            ),
            if (!isUser)
              for (final card in message.cards)
                CoachChatMessageCardView(card: card),
            if (!isUser &&
                (message.id.startsWith('coach_program_redirect_') ||
                    message.id.startsWith('coach_daily_limit_'))) ...<Widget>[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: FilledButton.icon(
                  onPressed: () => WorkoutProgramRequestNavigation.open(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: t.accent,
                    foregroundColor: t.onAccent,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: GymTypography.metaStrong,
                  ),
                  icon: const Icon(LucideIcons.sparkles, size: 16),
                  label: const Text('ساخت برنامه اختصاصی من'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Clean Persian-safe markdown renderer for headings, bullets, `code`, and `**bold**`.
List<InlineSpan> _parseInlineMarkdown(String input, TextStyle base) {
  final boldStyle = base.copyWith(fontWeight: GymWeights.bold);
  final headingStyle = base.copyWith(
    fontWeight: GymWeights.bold,
    fontSize: 18,
  );
  final codeStyle = base.tabular.copyWith(fontWeight: GymWeights.bold);

  final lines = input.split('\n');
  final spans = <InlineSpan>[];

  for (var i = 0; i < lines.length; i++) {
    var line = lines[i];
    TextStyle lineBase = base;

    final headingMatch = RegExp(r'^\s*#{1,4}\s+(.+)$').firstMatch(line);
    if (headingMatch != null) {
      line = headingMatch.group(1)!.trim();
      lineBase = headingStyle;
    } else if (RegExp(r'^\s*[-*]\s+').hasMatch(line)) {
      line = line.replaceFirst(RegExp(r'^\s*[-*]\s+'), '• ');
    }

    final inlinePattern = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');
    var start = 0;
    for (final match in inlinePattern.allMatches(line)) {
      if (match.start > start) {
        spans.add(
          TextSpan(text: line.substring(start, match.start), style: lineBase),
        );
      }
      if (match.group(1) != null) {
        spans.add(TextSpan(text: match.group(1), style: boldStyle));
      } else if (match.group(2) != null) {
        spans.add(TextSpan(text: match.group(2), style: codeStyle));
      }
      start = match.end;
    }
    if (start < line.length) {
      spans.add(TextSpan(text: line.substring(start), style: lineBase));
    }
    if (i < lines.length - 1) {
      spans.add(TextSpan(text: '\n', style: base));
    }
  }

  if (spans.isEmpty) {
    spans.add(TextSpan(text: input, style: base));
  }
  return spans;
}
