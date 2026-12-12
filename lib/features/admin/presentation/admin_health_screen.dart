import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/charts/app_line_chart.dart';
import '../../../core/widgets/widgets.dart';
import 'admin_shell.dart';

class AdminHealthScreen extends ConsumerStatefulWidget {
  const AdminHealthScreen({super.key});

  @override
  ConsumerState<AdminHealthScreen> createState() => _AdminHealthScreenState();
}

class _AdminHealthScreenState extends ConsumerState<AdminHealthScreen> {
  AdminOverviewOut? _overview;
  SystemMetricsOut? _metrics;
  List<AdminMetricPoint> _history = [];
  List<AdminProviderOut> _providers = [];
  String? _alertResult;
  bool _liveMode = true;
  DateTime? _lastUpdatedAt;
  bool _loading = true;
  Failure? _error;
  Timer? _timer;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_liveMode) _load(silent: true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    final gateway = _gateway;
    final overview = await gateway.getAdminOverview();
    final metrics = await gateway.getSystemMetrics();
    final history = await gateway.getMetricsHistory(
      range: '24h',
      interval: '5m',
    );
    final providers = await gateway.getProviders();
    if (!mounted) return;
    setState(() {
      _overview = overview.valueOrNull;
      _metrics = metrics.valueOrNull;
      _history = history.valueOrNull ?? [];
      _providers = providers.valueOrNull ?? [];
      _lastUpdatedAt = DateTime.now().toUtc();
      if (!silent) {
        _loading = false;
        _error = overview.errorOrNull;
      }
    });
  }

  Future<void> _testAlert() async {
    final result = await _gateway.sendTestAlert();
    if (!mounted) return;
    setState(() {
      _alertResult = switch (result) {
        Success(:final value) =>
          'Test alert complete: email_sent=${value.emailSent}, '
              'admins_notified=${value.adminsNotified}',
        Err(:final error) => error.message,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AdminShell(
      title: 'System Health',
      subtitle: 'Service health, CPU/RAM metrics, and provider quotas',
      current: 'health',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _lastUpdatedAt == null
                      ? 'Connecting…'
                      : 'Last telemetry tick: ${formatUtcShort(_lastUpdatedAt)}',
                  style: AppText.mono.copyWith(
                    color: c.textMuted,
                    fontSize: 10,
                  ),
                ),
              ),
              SecondaryButton(
                label: _liveMode ? 'Live · 3s' : 'Paused',
                compact: true,
                icon: _liveMode ? Icons.pause : Icons.play_arrow,
                onPressed: () => setState(() => _liveMode = !_liveMode),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_loading) ...[
            const DataStateView(
              state: DataStateKind.loading,
              title: 'Loading system health…',
            ),
          ] else if (_error != null)
            DataStateView(
              state: _error is NetworkFailure
                  ? DataStateKind.disconnected
                  : DataStateKind.failed,
              message: _error!.message,
              onRetry: _load,
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'Sources Connected',
                    value: _overview == null
                        ? '-'
                        : '${_overview!.sourcesConnected} / '
                              '${_overview!.sourcesTotal}',
                    subtitle: _overview == null
                        ? null
                        : 'Events/min: '
                              '${_overview!.eventsPerMinute.toStringAsFixed(1)}',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Open Alerts (24h)',
                    value: '${_overview?.openAlerts24h ?? '-'}',
                    subtitle: _overview?.uptimePct24h == null
                        ? null
                        : 'Uptime: '
                              '${_overview!.uptimePct24h!.toStringAsFixed(2)}%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'CPU / Memory',
                    value: _metrics == null
                        ? '-'
                        : '${_metrics!.cpuPercent.toStringAsFixed(1)}% / '
                              '${_metrics!.memoryPercent?.toStringAsFixed(1) ?? '-'}%',
                    subtitle: _metrics?.eventLoopLagMs == null
                        ? null
                        : 'Loop lag: '
                              '${_metrics!.eventLoopLagMs!.toStringAsFixed(2)} ms',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Registered Users',
                    value: '${_overview?.registeredUsers ?? '-'}',
                    subtitle:
                        'Active 24h: '
                        '${_overview?.activeUsers24h ?? '-'}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'CPU & Memory Utilization (24h)',
              subtitle: 'Sampled process telemetry',
              child: _history.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No historical metric samples yet',
                    )
                  : AppLineChart(
                      series: [
                        AppLineSeries(
                          name: 'CPU %',
                          color: c.positive,
                          points: _history
                              .where((p) => p.cpuPercent != null)
                              .map((p) => AppChartPoint(p.ts, p.cpuPercent!))
                              .toList(),
                        ),
                        AppLineSeries(
                          name: 'RAM %',
                          color: c.info,
                          points: _history
                              .where((p) => p.memoryPercent != null)
                              .map((p) => AppChartPoint(p.ts, p.memoryPercent!))
                              .toList(),
                        ),
                      ],
                      height: 200,
                      minY: 0,
                      maxY: 100,
                      semanticsLabel:
                          'CPU and memory utilization over the last 24 hours',
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Third-Party Provider Metrics',
              subtitle: 'Latency, call counts, and error rates',
              action: SecondaryButton(
                label: 'Test Alert',
                compact: true,
                onPressed: _testAlert,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_alertResult != null) ...[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _alertResult!,
                        style: AppText.captionSmall.copyWith(
                          color: c.accentText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_providers.isEmpty)
                    const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No provider metrics recorded yet',
                    )
                  else ...[
                    const TableHeader(
                      cells: ['Provider', 'Calls', 'Errors', 'Avg'],
                      flex: [3, 2, 2, 3],
                    ),
                    for (final provider in _providers) ...[
                      TableRowView(
                        cells: [
                          provider.name,
                          '${provider.calls}',
                          '${provider.errors}',
                          provider.avgLatencyMs == null
                              ? '-'
                              : '${provider.avgLatencyMs!.toStringAsFixed(1)} ms',
                        ],
                        colors: [null, null, c.negative, null],
                      ),
                      const RowDivider(),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_metrics != null)
              AppCard(
                title: 'Runtime',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    KeyValueRow(label: 'Host', value: _metrics!.host),
                    KeyValueRow(label: 'PID', value: '${_metrics!.pid}'),
                    KeyValueRow(
                      label: 'CPU cores',
                      value: '${_metrics!.cpuCount}',
                    ),
                    KeyValueRow(label: 'Python', value: _metrics!.python),
                    KeyValueRow(label: 'Platform', value: _metrics!.platform),
                    KeyValueRow(
                      label: 'Sampled',
                      value: formatUtcDate(_metrics!.sampledAt),
                    ),
                  ],
                ),
              ),
            if (_overview != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Overview generated ${formatUtcDate(_overview!.generatedAt)}',
                  style: AppText.mono.copyWith(color: c.textMuted, fontSize: 9),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
