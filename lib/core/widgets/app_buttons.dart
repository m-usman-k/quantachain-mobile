import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../theme/spacing.dart';

/// Website primary action: green gradient in dark, flat green in light.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.compact = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkTheme;
    final enabled = onPressed != null && !isLoading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: Ink(
            decoration: BoxDecoration(
              gradient: enabled && isDark ? AppGradients.action : null,
              color: enabled ? (isDark ? null : c.primary) : c.disabledBg,
              borderRadius: BorderRadius.circular(AppSpacing.radius),
              border: Border.all(color: enabled ? c.primary : c.border),
            ),
            child: Container(
              height: compact ? 34 : AppSpacing.buttonHeight,
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
              alignment: Alignment.center,
              child: isLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.onPrimary,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(
                            icon,
                            size: 16,
                            color: enabled ? c.onPrimary : c.disabledText,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.button.copyWith(
                              color: enabled ? c.onPrimary : c.disabledText,
                              fontSize: compact ? 12 : 14,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Website secondary action: surface + strong border.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.icon,
    this.compact = false,
    this.danger = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final bool compact;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkTheme;
    final enabled = onPressed != null && !isLoading;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(AppSpacing.radius),
          child: Ink(
            decoration: BoxDecoration(
              gradient: isDark ? AppGradients.surface : null,
              color: isDark ? null : c.surface,
              borderRadius: BorderRadius.circular(AppSpacing.radius),
              border: Border.all(color: danger ? c.negative : c.borderStrong),
            ),
            child: Container(
              height: compact ? 34 : AppSpacing.buttonHeight,
              padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 16),
              alignment: Alignment.center,
              child: isLoading
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.textSecondary,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(
                            icon,
                            size: 15,
                            color: danger ? c.negative : c.textSecondary,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.button.copyWith(
                              color: danger ? c.negative : c.textPrimary,
                              fontSize: compact ? 11 : 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact text-style link button.
class LinkButton extends StatelessWidget {
  const LinkButton({required this.label, this.onPressed, super.key});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: c.accentText,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        minimumSize: const Size(0, AppSpacing.minTouchTarget),
        textStyle: AppText.caption,
      ),
      child: Text(label),
    );
  }
}
