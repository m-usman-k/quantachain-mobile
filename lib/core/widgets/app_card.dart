import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../theme/spacing.dart';

/// Website `Card`: surface, 1 px border, radius 22, optional header.
class AppCard extends StatelessWidget {
  const AppCard({
    this.title,
    this.subtitle,
    this.action,
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.margin,
    super.key,
  });

  final String? title;
  final String? subtitle;
  final Widget? action;
  final Widget child;
  final double padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkTheme;
    final hasHeader = title != null || subtitle != null || action != null;

    return Container(
      margin: margin,
      padding: EdgeInsets.all(padding),
      decoration: BoxDecoration(
        gradient: isDark ? AppGradients.surface : null,
        color: isDark ? null : c.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(color: c.border),
        boxShadow: isDark
            ? [...AppShadows.materialEdge, ...AppShadows.elevation1]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (hasHeader) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(
                          title!,
                          style: AppText.cardTitle.copyWith(
                            color: c.textPrimary,
                          ),
                        ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: AppText.kicker.copyWith(color: c.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: action!,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Divider(color: c.border, height: 1),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
  }
}

/// Small caps label above section titles.
class Kicker extends StatelessWidget {
  const Kicker(this.text, {this.color, super.key});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: AppText.kicker.copyWith(color: color ?? context.colors.textMuted),
  );
}
