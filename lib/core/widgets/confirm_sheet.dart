import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../theme/spacing.dart';
import 'app_buttons.dart';

/// Confirmation sheet matching the website's `ConfirmDialog`.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  String? description,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool danger = false,
  Widget? child,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final c = ctx.colors;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: AppText.cardTitle.copyWith(color: c.textPrimary),
              ),
              if (description != null) ...[
                const SizedBox(height: 6),
                Text(
                  description,
                  style: AppText.caption.copyWith(
                    color: c.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
              if (child != null) ...[const SizedBox(height: 12), child],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: cancelLabel,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: danger
                        ? _DangerButton(
                            label: confirmLabel,
                            onPressed: () => Navigator.of(ctx).pop(true),
                          )
                        : PrimaryButton(
                            label: confirmLabel,
                            onPressed: () => Navigator.of(ctx).pop(true),
                          ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? false;
}

class _DangerButton extends StatelessWidget {
  const _DangerButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        child: Ink(
          decoration: BoxDecoration(
            color: c.negative,
            borderRadius: BorderRadius.circular(AppSpacing.radius),
          ),
          child: Container(
            height: AppSpacing.buttonHeight,
            alignment: Alignment.center,
            child: Text(
              label,
              style: AppText.button.copyWith(color: c.onPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
