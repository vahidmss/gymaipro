import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/components/gym_back_button.dart';
import 'package:gymaipro/design_system/layout/page_padding.dart';
import 'package:gymaipro/design_system/layout/responsive_breakpoints.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';

/// Standard page scaffold — uses [GymTokens] flat surface & hairline chrome.
class GymPageScaffold extends StatelessWidget {
  const new({
    required this.body,
    this.title,
    this.actions,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.useSafeArea = true,
    this.centerContent = true,
    this.padding,
    this.resizeToAvoidBottomInset = true,
    this.onBack,
    this.showBack,
    super.key,
  });

  final Widget body;
  final String? title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;
  final bool useSafeArea;
  final bool centerContent;
  final EdgeInsetsGeometry? padding;
  final bool resizeToAvoidBottomInset;

  /// Custom back handler (e.g. layered dismiss before pop).
  /// When set, an in-app back button is always shown.
  final VoidCallback? onBack;

  /// Force show/hide the in-app back button.
  /// Default: show when [onBack] is set or the route can pop.
  final bool? showBack;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final brightness = Theme.of(context).brightness;

    Widget content = body;
    if (padding != null) {
      content = GymPagePadding(padding: padding, child: content);
    }

    if (centerContent) {
      final maxWidth = GymBreakpoints.contentMaxWidth(
        MediaQuery.sizeOf(context).width,
      );
      content = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: content,
        ),
      );
    }

    if (useSafeArea) {
      content = SafeArea(child: content);
    }

    final wantsBack =
        showBack ?? (onBack != null || GymBackButton.shouldShow(context));

    return Directionality(
      textDirection: GymTypography.direction,
      child: Scaffold(
        backgroundColor: t.bg,
        resizeToAvoidBottomInset: resizeToAvoidBottomInset,
        appBar: title == null
            ? null
            : AppBar(
                systemOverlayStyle: AppTheme.systemOverlayStyleFor(brightness),
                backgroundColor: t.chrome,
                foregroundColor: t.textPrimary,
                elevation: 0,
                scrolledUnderElevation: 0,
                surfaceTintColor: Colors.transparent,
                // Explicit leading — Safari system-back is unreliable on web.
                automaticallyImplyLeading: false,
                leading: wantsBack
                    ? GymBackButton(onPressed: onBack, color: t.textPrimary)
                    : null,
                title: Text(
                  title!,
                  style: GymTypography.heading.copyWith(color: t.textPrimary),
                ),
                actions: actions,
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: ColoredBox(
                    color: t.borderSubtle,
                    child: const SizedBox(height: 1, width: double.infinity),
                  ),
                ),
              ),
        body: content,
        floatingActionButton: floatingActionButton,
        bottomNavigationBar: bottomNavigationBar,
      ),
    );
  }
}
