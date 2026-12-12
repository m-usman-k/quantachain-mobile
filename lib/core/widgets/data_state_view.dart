import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_buttons.dart';

/// The website's 7 honest data states.
enum DataStateKind {
  loading,
  empty,
  partial,
  stale,
  disconnected,
  failed,
  unsupported,
}

/// Website `DataState`: a compact status strip with an optional retry.
class DataStateView extends StatelessWidget {
  const DataStateView({
    required this.state,
    this.title,
    this.message,
    this.onRetry,
    super.key,
  });

  final DataStateKind state;
  final String? title;
  final String? message;
  final VoidCallback? onRetry;

  static String defaultTitle(DataStateKind state) => switch (state) {
    DataStateKind.loading => 'Loading…',
    DataStateKind.empty => 'No records',
    DataStateKind.partial => 'Partial data',
    DataStateKind.stale => 'Stale data',
    DataStateKind.disconnected => 'Disconnected',
    DataStateKind.failed => 'Request failed',
    DataStateKind.unsupported => 'Unsupported',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = switch (state) {
      DataStateKind.loading => c.textMuted,
      DataStateKind.empty => c.textMuted,
      DataStateKind.partial => c.warning,
      DataStateKind.stale => c.warning,
      DataStateKind.disconnected => c.negative,
      DataStateKind.failed => c.negative,
      DataStateKind.unsupported => c.info,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: c.rail,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          if (state == DataStateKind.loading)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: c.textMuted,
              ),
            )
          else
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
            ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title ?? defaultTitle(state),
                  style: AppText.caption.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    message!,
                    style: AppText.captionSmall.copyWith(color: c.textMuted),
                  ),
                ],
              ],
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(width: 8),
            SecondaryButton(label: 'Retry', compact: true, onPressed: onRetry),
          ],
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({this.title = 'No records', this.message, super.key});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) =>
      DataStateView(state: DataStateKind.empty, title: title, message: message);
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    this.title = 'Request failed',
    this.message,
    this.onRetry,
    this.unsupported = false,
    super.key,
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final bool unsupported;

  @override
  Widget build(BuildContext context) => DataStateView(
    state: unsupported ? DataStateKind.unsupported : DataStateKind.failed,
    title: title,
    message: message,
    onRetry: onRetry,
  );
}

class SkeletonLoader extends StatelessWidget {
  const SkeletonLoader({
    this.height = 16,
    this.width,
    this.lines = 3,
    super.key,
  });

  final double height;
  final double? width;
  final int lines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines; i++) ...[
          Container(
            height: height,
            width: width ?? (i == lines - 1 ? 180 : double.infinity),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          if (i < lines - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.kicker,
    this.trailing,
    super.key,
  });

  final String title;
  final String? kicker;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kicker != null) ...[
                Text(
                  kicker!.toUpperCase(),
                  style: AppText.kicker.copyWith(color: c.textMuted),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                title,
                style: AppText.heroDisplay.copyWith(
                  fontSize: 22,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class KeyValueRow extends StatelessWidget {
  const KeyValueRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.mono = true,
    super.key,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = mono ? AppText.mono : AppText.body;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: c.textMuted),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 2,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: style.copyWith(
                color: valueColor ?? c.textPrimary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ChipFilter extends StatelessWidget {
  const ChipFilter({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label filter',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? c.primary : c.rail,
            borderRadius: BorderRadius.circular(10),
            border: selected ? null : Border.all(color: c.border),
          ),
          child: Text(
            label,
            style: AppText.caption.copyWith(
              color: selected ? c.onPrimary : c.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    required this.tabs,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> tabs;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.rail,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: Wrap(
        spacing: 0,
        runSpacing: 2,
        children: [
          for (final tab in tabs)
            InkWell(
              onTap: () => onSelected(tab),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: tab == selected ? c.accentSoft : null,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  tab,
                  style: AppText.captionSmall.copyWith(
                    color: tab == selected ? c.accentText : c.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
