import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';

class ArticleContent extends StatelessWidget {
  const ArticleContent({
    required this.contentHtml,
    this.stripDuplicateTitle,
    super.key,
  });

  final String contentHtml;

  /// اگر اولین h1/h2 تقریباً همان عنوان صفحه باشد، حذف می‌شود تا تکرار نشود.
  final String? stripDuplicateTitle;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final html = _prepareHtml(contentHtml, stripDuplicateTitle);

    return Html(
      data: html,
      onLinkTap: (url, _, __) {
        if (url == null || url.trim().isEmpty) return;
        final uri = Uri.tryParse(url.trim());
        if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
          return;
        }
        launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'باز کردن لینک ممکن نشد',
                  textDirection: TextDirection.rtl,
                ),
              ),
            );
          }
          return false;
        });
      },
      style: {
        'body': Style(
          color: t.textPrimary,
          fontSize: FontSize(15),
          lineHeight: const LineHeight(1.8),
          margin: Margins.zero,
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
          letterSpacing: 0,
        ),
        'p': Style(
          margin: Margins.only(top: 0, bottom: 12),
          padding: HtmlPaddings.zero,
        ),
        'ul': Style(
          margin: Margins.only(top: 4, bottom: 12),
          padding: HtmlPaddings.only(right: 16),
        ),
        'ol': Style(
          margin: Margins.only(top: 4, bottom: 12),
          padding: HtmlPaddings.only(right: 16),
        ),
        'li': Style(
          margin: Margins.only(bottom: 6),
          fontSize: FontSize(15),
          lineHeight: const LineHeight(1.75),
        ),
        'h1': Style(
          color: t.textPrimary,
          fontSize: FontSize(18),
          fontWeight: GymWeights.bold,
          lineHeight: const LineHeight(1.4),
          margin: Margins.only(top: 22, bottom: 8),
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
          letterSpacing: 0,
        ),
        'h2': Style(
          color: t.textPrimary,
          fontSize: FontSize(18),
          fontWeight: GymWeights.bold,
          lineHeight: const LineHeight(1.4),
          margin: Margins.only(top: 20, bottom: 8),
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
          letterSpacing: 0,
        ),
        'h3': Style(
          color: t.textPrimary,
          fontSize: FontSize(15),
          fontWeight: GymWeights.bold,
          lineHeight: const LineHeight(1.45),
          margin: Margins.only(top: 16, bottom: 6),
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
          letterSpacing: 0,
        ),
        'h4': Style(
          color: t.textPrimary,
          fontSize: FontSize(15),
          fontWeight: GymWeights.bold,
          margin: Margins.only(top: 12, bottom: 6),
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
        ),
        'h5': Style(
          color: t.textPrimary,
          fontSize: FontSize(15),
          fontWeight: GymWeights.bold,
          margin: Margins.only(top: 10, bottom: 4),
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
        ),
        'h6': Style(
          color: t.textPrimary,
          fontSize: FontSize(13),
          fontWeight: GymWeights.bold,
          margin: Margins.only(top: 8, bottom: 4),
          padding: HtmlPaddings.zero,
          fontFamily: AppTheme.fontFamily,
        ),
        'hr': Style(
          margin: Margins.symmetric(vertical: 16),
          border: Border(top: BorderSide(color: t.borderSubtle)),
        ),
        'blockquote': Style(
          margin: Margins.symmetric(vertical: 12),
          padding: HtmlPaddings.only(right: 12, top: 4, bottom: 4),
          border: Border(right: BorderSide(color: t.accent, width: 2)),
          color: t.textSecondary,
        ),
      },
    );
  }

  static String _prepareHtml(String raw, String? title) {
    if (title == null || title.trim().isEmpty) return raw;
    final normalizedTitle = _normalize(title);
    final headingRe = RegExp(
      r'<(h[12])[^>]*>(.*?)</\1>',
      caseSensitive: false,
      dotAll: true,
    );
    final match = headingRe.firstMatch(raw);
    if (match == null) return raw;
    final headingText = _normalize(
      match.group(2)!.replaceAll(RegExp('<[^>]*>'), ''),
    );
    if (headingText.isEmpty) return raw;
    final similar =
        headingText == normalizedTitle ||
        headingText.contains(normalizedTitle) ||
        normalizedTitle.contains(headingText);
    if (!similar) return raw;
    return raw.replaceFirst(match.group(0)!, '');
  }

  static String _normalize(String s) {
    return s
        .replaceAll(RegExp(r'[\u200c\u200f\u202a-\u202e]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .toLowerCase();
  }
}
