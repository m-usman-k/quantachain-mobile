import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../theme/spacing.dart';

/// Standard screen shell: title block, optional actions, scrollable body,
/// optional bottom navigation. In dark mode the website's page gradient sits
/// behind everything.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    this.title,
    this.titleWidget,
    this.subtitle,
    this.titleLeading,
    this.actions,
    required this.body,
    this.bottomNav,
    this.scrollable = true,
    this.padding = AppSpacing.screenPadding,
    this.onTitleLongPress,
    this.resizeToAvoidBottomInset = true,
    super.key,
  });

  final String? title;

  /// Replaces [title] when provided (e.g. a RichText brand wordmark).
  final Widget? titleWidget;
  final String? subtitle;
  final Widget? titleLeading;
  final Widget? actions;
  final Widget body;
  final Widget? bottomNav;
  final bool scrollable;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTitleLongPress;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkTheme;
    final hasTitle = title != null || titleWidget != null || subtitle != null;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasTitle)
          Padding(
            padding: EdgeInsets.fromLTRB(
              padding.resolve(Directionality.of(context)).left,
              14,
              padding.resolve(Directionality.of(context)).right,
              10,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (titleLeading != null) ...[
                  titleLeading!,
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: GestureDetector(
                    onLongPress: onTitleLongPress,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (titleWidget != null)
                          DefaultTextStyle.merge(
                            style: AppText.screenTitle.copyWith(
                              color: c.textPrimary,
                            ),
                            child: titleWidget!,
                          )
                        else if (title != null)
                          Text(
                            title!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.screenTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        if (subtitle != null) ...[
                          const SizedBox(height: AppSpacing.titleSubtitleGap),
                          Text(
                            subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.screenSubtitle.copyWith(
                              color: c.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (actions != null) ...[const SizedBox(width: 8), actions!],
              ],
            ),
          ),
        Expanded(
          child: scrollable
              ? SingleChildScrollView(padding: padding, child: body)
              : Padding(padding: padding, child: body),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: c.bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isDark ? AppGradients.page : null,
          color: isDark ? null : c.bg,
        ),
        child: SafeArea(bottom: bottomNav != null, child: content),
      ),
      bottomNavigationBar: bottomNav,
    );
  }
}
