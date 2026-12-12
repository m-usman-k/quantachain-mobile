import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/report_share_service.dart';
import '../../../core/widgets/widgets.dart';
import 'admin_shell.dart';

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  List<AdminAuditLogOut> _logs = [];
  List<AdminLogRecordOut> _appLogs = [];
  String? _verifyMsg;
  bool _loading = true;
  Timer? _timer;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final gateway = _gateway;
    final page = await gateway.getAuditLogs(limit: 50);
    final recent = await gateway.getRecentLogs(limit: 30);
    if (!mounted) return;
    setState(() {
      _logs = page.valueOrNull?.items ?? [];
      _appLogs = recent.valueOrNull ?? [];
      _loading = false;
    });
  }

  Future<void> _verify() async {
    final result = await _gateway.verifyAuditChain();
    if (!mounted) return;
    setState(() {
      _verifyMsg = switch (result) {
        Success(:final value) =>
          'Hash chain ${value.valid ? 'VALID' : 'INVALID'} '
              '(${value.checked} entries checked)',
        Err(:final error) => error.message,
      };
    });
  }

  Future<void> _export(String format) async {
    final raw = await _gateway.exportAudit(format);
    if (!mounted) return;
    switch (raw) {
      case Success(:final value):
        await ref
            .read(reportShareServiceProvider)
            .saveAndShare(
              bytes: value.codeUnits,
              filename: 'quantachain-audit.$format',
            );
      case Err(:final error):
        setState(() => _verifyMsg = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminShell(
      title: 'Audit Trail & Logs',
      subtitle: 'Protected security & administrative audit events',
      current: 'audit',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            title: 'Hash-Chained Audit Events',
            action: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                SecondaryButton(
                  label: 'CSV',
                  compact: true,
                  icon: Icons.download,
                  onPressed: () => _export('csv'),
                ),
                SecondaryButton(
                  label: 'JSON',
                  compact: true,
                  icon: Icons.download,
                  onPressed: () => _export('json'),
                ),
                PrimaryButton(
                  label: 'Verify Chain',
                  compact: true,
                  onPressed: _verify,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_verifyMsg != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _verifyMsg!,
                      style: AppText.captionSmall.copyWith(color: c.accentText),
                    ),
                  ),
                ],
                if (_loading)
                  const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading audit logs…',
                  )
                else if (_logs.isEmpty)
                  const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No audit events recorded',
                  )
                else
                  Column(
                    children: [
                      for (final entry in _logs) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${entry.action} (${entry.resource})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  AppBadge(
                                    entry.outcome,
                                    tone: entry.outcome == 'success'
                                        ? AppBadgeTone.success
                                        : AppBadgeTone.danger,
                                  ),
                                ],
                              ),
                              Text(
                                '${entry.actorEmail ?? 'system'} · '
                                '${formatUtcDate(entry.createdAt)} · '
                                'hash ${shortenHash(entry.hash, head: 8, tail: 6)}',
                                style: AppText.mono.copyWith(
                                  color: c.textMuted,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Recent Application Logs',
            subtitle: 'Structured backend log records (secrets redacted)',
            child: _appLogs.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No recent log records',
                  )
                : Column(
                    children: [
                      for (final record in _appLogs) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AppBadge(
                                    record.level,
                                    tone:
                                        record.level == 'error' ||
                                            record.level == 'critical'
                                        ? AppBadgeTone.danger
                                        : AppBadgeTone.neutral,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      record.event,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.mono.copyWith(
                                        color: c.textSecondary,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                '${record.timestamp} · ${record.logger}'
                                '${record.requestId == null ? '' : ' · req=${record.requestId}'}',
                                style: AppText.mono.copyWith(
                                  color: c.textMuted,
                                  fontSize: 8.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
