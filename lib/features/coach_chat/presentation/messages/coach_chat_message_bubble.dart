import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_theme_context.dart';
import 'package:gymaipro/features/coach_chat/domain/coach_chat_models.dart';
import 'package:gymaipro/features/coach_chat/presentation/cards/coach_chat_cards.dart';
import 'package:gymaipro/features/product_experience/navigation/workout_program_request_navigation.dart';
import 'package:gymaipro/features/product_experience/product_copy.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Message bubble styled like private chat — gold user / card coach.
class CoachChatMessageBubble extends StatelessWidget {
  const CoachChatMessageBubble({required this.message, super.key});

  final CoachChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == CoachChatMessageRole.user;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textStyle = TextStyle(
      fontFamily: AppTheme.fontFamily,
      fontSize: 15,
      height: 1.55,
      fontWeight: FontWeight.w600,
      color: isUser ? AppTheme.onGoldColor : context.textColor,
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
          maxWidth: MediaQuery.sizeOf(context).width * 0.78,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: isUser
              ? LinearGradient(colors: context.goldGradientColors)
              : null,
          color: isUser ? null : context.cardColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isUser ? 20 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 20),
          ),
          border: isUser
              ? null
              : Border.all(
                  color: AppTheme.goldColor.withValues(
                    alpha: isDark ? 0.22 : 0.3,
                  ),
                ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppTheme.goldColor.withValues(
                alpha: isDark ? 0.1 : 0.14,
              ),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (!isUser) ...<Widget>[
              Text(
                ProductCopy.coachName,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: context.gymPrimary,
                ),
              ),
              const SizedBox(height: 6),
            ],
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
                child: FilledButton.icon(
                  onPressed: () => WorkoutProgramRequestNavigation.open(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.goldColor,
                    foregroundColor: AppTheme.onGoldColor,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(LucideIcons.sparkles, size: 16),
                  label: Text(
                    'ساخت برنامه اختصاصی من',
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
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
  final boldStyle = base.copyWith(fontWeight: FontWeight.w800);
  final headingStyle = base.copyWith(
    fontWeight: FontWeight.w800,
    fontSize: (base.fontSize ?? 15) + 1,
  );
  final codeStyle = base.copyWith(
    fontFamily: 'monospace',
    fontWeight: FontWeight.w700,
  );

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
