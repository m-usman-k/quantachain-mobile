import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/report_share_service.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/charts/app_line_chart.dart';
import '../../../core/widgets/widgets.dart';

class ForecastsScreen extends ConsumerStatefulWidget {
  const ForecastsScreen({super.key});

  @override
  ConsumerState<ForecastsScreen> createState() => _ForecastsScreenState();
}

class _ForecastsScreenState extends ConsumerState<ForecastsScreen> {
  String _symbol = 'BTC';
  SymbolForecastOut? _forecast;
  List<MatrixRow> _matrixRows = [];
  List<HorizonOut> _history = [];
  List<ReportOut> _reports = [];
  String? _reportMsg;
  bool _loading = true;
  Failure? _error;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final gateway = _gateway;
    final forecast = await gateway.getPrediction(_symbol);
    final matrix = await gateway.getPredictionMatrix();
    final history = await gateway.getPredictionHistory(_symbol, horizon: '24h');
    final reports = await gateway.getPredictionReports(limit: 10);
    if (!mounted) return;
    setState(() {
      _forecast = forecast.valueOrNull;
      _matrixRows = matrix.valueOrNull?.rows ?? [];
      _history = history.valueOrNull ?? [];
      _reports = reports.valueOrNull?.items ?? [];
      _loading = false;
      _error = forecast.errorOrNull;
    });
  }

  Future<void> _generateReport() async {
    final result = await _gateway.generatePredictionReport(_symbol);
    if (!mounted) return;
    setState(() {
      _reportMsg = switch (result) {
        Success(:final value) => 'Report ${value.status}: ${value.title}',
        Err(:final error) => error.message,
      };
    });
    await _load();
  }

  Future<void> _download(ReportOut report) async {
    final url = report.downloadUrl.startsWith('http')
        ? report.downloadUrl
        : '${BackendConfig.backendOrigin}${report.downloadUrl}';
    final bytes = await _gateway.downloadFile(url);
    if (!mounted) return;
    switch (bytes) {
      case Success(:final value):
        await ref
            .read(reportShareServiceProvider)
            .saveAndShare(
              bytes: value,
              filename:
                  'quantachain-${report.symbol ?? 'report'}-${report.id}.pdf',
            );
      case Err(:final error):
        setState(() => _reportMsg = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final forecast = _forecast;
    final vol = forecast?.volatility;
    final path = forecast?.path ?? [];
    final accuracyBuckets = forecast?.accuracy.byHorizon ?? [];
    final signals = forecast?.signals ?? [];
    final h24 = forecast?.horizon('24h');
    final expired = isForecastExpired(h24?.targetTime);

    return AppScaffold(
      title: 'Forecasts',
      subtitle: '24h volatility and price trajectory',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final s in const ['BTC', 'ETH'])
                MiniPill(
                  label: '${s}USDT',
                  selected: _symbol == s,
                  onTap: () {
                    setState(() => _symbol = s);
                    _load();
                  },
                ),
              SecondaryButton(
                label: 'PDF Report',
                icon: Icons.description_outlined,
                compact: true,
                onPressed: _generateReport,
              ),
            ],
          ),
          if (_reportMsg != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.primary.withValues(alpha: 0.4)),
              ),
              child: Text(
                _reportMsg!,
                style: AppText.caption.copyWith(color: c.accentText),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (_loading) ...[
            const DataStateView(
              state: DataStateKind.loading,
              title: 'Loading forecast outputs…',
            ),
          ] else if (_error != null)
            DataStateView(
              state: _error is NetworkFailure
                  ? DataStateKind.disconnected
                  : DataStateKind.failed,
              message: _error!.message,
              onRetry: _load,
            )
          else if (forecast != null) ...[
            if (expired)
              DataStateView(
                state: DataStateKind.stale,
                title: 'Published forecast horizon has expired',
                message:
                    'Target window has passed without a newer forecast replacement.',
                onRetry: _load,
              ),
            if (expired) const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: '24h Forecast Vol',
                    value: vol?.forecast24hHorizonPct == null
                        ? 'Unavailable'
                        : '${vol!.forecast24hHorizonPct!.toStringAsFixed(2)}%',
                    subtitle: vol == null ? null : 'Regime: ${vol.regime}',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Realised Vol',
                    value: vol?.realized24hPct == null
                        ? '-'
                        : '${vol!.realized24hPct!.toStringAsFixed(2)}%',
                    subtitle:
                        '7d: ${vol?.realized7dPct?.toStringAsFixed(2) ?? '-'}%',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: MetricTile(
                    label: 'EWMA / GARCH',
                    value:
                        '${vol?.ewmaPct?.toStringAsFixed(2) ?? '-'} / '
                        '${vol?.garchPct?.toStringAsFixed(2) ?? '-'}',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: MetricTile(
                    label: 'Forecaster',
                    value: forecast.model.forecaster,
                    subtitle: forecast.model.lstmEnabled
                        ? 'LSTM enabled'
                        : 'Statistical / Ensemble',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            AppCard(
              title: '${forecast.pair} Forecast Trajectory & Interval',
              subtitle:
                  'Dashed trajectory & cutoff marker distinguish forecasts '
                  'from observed prices',
              child: path.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No forecast trajectory published',
                      message:
                          'Insufficient history or missing completed candle '
                          'inputs prevents an unsupported forecast.',
                    )
                  : AppLineChart(
                      series: [
                        AppLineSeries(
                          name: 'Forecast',
                          points: path
                              .map((p) => AppChartPoint(p.t, p.point))
                              .toList(),
                          color: c.info,
                          dashed: true,
                        ),
                      ],
                      band: AppBand(
                        upper: path
                            .map((p) => AppChartPoint(p.t, p.upper))
                            .toList(),
                        lower: path
                            .map((p) => AppChartPoint(p.t, p.lower))
                            .toList(),
                        color: c.info.withValues(alpha: 0.14),
                      ),
                      markers: [
                        AppVerticalMarker(
                          x: path.first.t,
                          color: c.warning,
                          label: 'Cutoff',
                        ),
                      ],
                      height: 200,
                      leftLabelFormatter: (v) => formatCurrency(v, decimals: 0),
                      semanticsLabel:
                          'Forecast trajectory with uncertainty band for '
                          '${forecast.pair}',
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Cross-Timeframe Forecast Matrix',
              subtitle: 'Latest 1h / 4h / 24h targets across tracked assets',
              child: _matrixRows.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No matrix rows available',
                    )
                  : Column(
                      children: [
                        const TableHeader(
                          cells: ['Pair', 'Current', '1h', '4h', '24h'],
                          flex: [3, 3, 2, 2, 2],
                        ),
                        for (final row in _matrixRows) ...[
                          TableRowView(
                            cells: [
                              row.pair,
                              formatCurrency(row.price),
                              formatCurrency(row.horizon('1h')?.targetPrice),
                              formatCurrency(row.horizon('4h')?.targetPrice),
                              formatCurrency(row.horizon('24h')?.targetPrice),
                            ],
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Evaluation Summary by Horizon',
              subtitle:
                  'Directional accuracy and MAPE across evaluated windows',
              child: accuracyBuckets.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No recorded evaluation summary',
                    )
                  : Column(
                      children: [
                        const TableHeader(
                          cells: ['Horizon', 'Dir. Acc', 'MAPE', 'Samples'],
                        ),
                        for (final row in accuracyBuckets) ...[
                          TableRowView(
                            cells: [
                              row.horizon,
                              '${row.directionalAccuracyPct.toStringAsFixed(1)}%',
                              '${row.mapePct.toStringAsFixed(2)}%',
                              '${row.count}',
                            ],
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Automated Signals',
              subtitle: 'Threshold-triggered analytical signals',
              child: signals.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No active signals',
                    )
                  : Column(
                      children: [
                        for (final sig in signals) ...[
                          InfoRow(
                            title: '${sig.symbol} · ${sig.action}',
                            subtitle:
                                '${sig.rationale} · '
                                '${formatUtcDate(sig.createdAt)}',
                            trailing: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  'Target: ${formatCurrency(sig.targetPrice)}',
                                  style: AppText.mono.copyWith(
                                    color: c.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                                Text(
                                  sig.horizon,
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
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Past 24h Forecast History ($_symbol)',
              subtitle: 'Versioned predictions vs realised outcomes',
              child: _history.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No historical forecasts evaluated yet',
                    )
                  : Column(
                      children: [
                        const TableHeader(
                          cells: ['Target', 'Predicted', 'Realised', 'Model'],
                          flex: [3, 2, 2, 2],
                        ),
                        for (final h in _history.take(10)) ...[
                          TableRowView(
                            cells: [
                              formatUtcDateTimeShort(h.targetTime),
                              formatCurrency(h.targetPrice),
                              formatCurrency(h.realizedPrice),
                              h.model,
                            ],
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 10),
            AppCard(
              title: 'Generated PDF Reports',
              subtitle: 'Confidence-scored analytical reports',
              child: _reports.isEmpty
                  ? const DataStateView(
                      state: DataStateKind.empty,
                      title: 'No generated PDF reports yet',
                    )
                  : Column(
                      children: [
                        for (final rep in _reports) ...[
                          InfoRow(
                            title: rep.title,
                            subtitle:
                                '${rep.status} · ${formatUtcDate(rep.createdAt)}',
                            trailing: SecondaryButton(
                              label: 'Download',
                              icon: Icons.download,
                              compact: true,
                              onPressed: () => _download(rep),
                            ),
                          ),
                          const RowDivider(),
                        ],
                      ],
                    ),
            ),
            const DisclaimerFooter(),
          ],
        ],
      ),
    );
  }
}
