import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../theme/spacing.dart';

enum AppBadgeTone { neutral, success, warning, danger, info }

/// Website `Badge` (tone-coloured pill).
class AppBadge extends StatelessWidget {
  const AppBadge(this.label, {this.tone = AppBadgeTone.neutral, super.key});

  final String label;
  final AppBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg) = switch (tone) {
      AppBadgeTone.neutral => (c.surfaceAlt, c.textSecondary),
      AppBadgeTone.success => (c.accentSoft, c.accentText),
      AppBadgeTone.warning => (c.warningSoft, c.warning),
      AppBadgeTone.danger => (c.dangerSoft, c.negative),
      AppBadgeTone.info => (c.infoSoft, c.info),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
      ),
      child: Text(
        label,
        style: AppText.kicker.copyWith(
          color: fg,
          letterSpacing: 0.4,
          fontSize: 10,
        ),
      ),
    );
  }
}

enum StatusKind {
  live,
  connecting,
  stale,
  degraded,
  disconnected,
  failed,
  notAssessed,
  unclassified,
  simulated,
}

/// Website `StatusPill`.
class StatusPill extends StatelessWidget {
  const StatusPill({required this.status, this.label, super.key});

  final StatusKind status;
  final String? label;

  static String defaultLabel(StatusKind status) => switch (status) {
    StatusKind.live => 'Live',
    StatusKind.connecting => 'Connecting',
    StatusKind.stale => 'Stale',
    StatusKind.degraded => 'Offline',
    StatusKind.disconnected => 'Disconnected',
    StatusKind.failed => 'Failed',
    StatusKind.notAssessed => 'Not Assessed',
    StatusKind.unclassified => 'Unclassified',
    StatusKind.simulated => 'Paper',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dot = switch (status) {
      StatusKind.live || StatusKind.simulated => c.primary,
      StatusKind.connecting => c.textMuted,
      StatusKind.stale || StatusKind.degraded => c.warning,
      StatusKind.disconnected || StatusKind.failed => c.negative,
      StatusKind.notAssessed || StatusKind.unclassified => c.textMuted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.rail,
        borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label ?? defaultLabel(status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.captionSmall.copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
