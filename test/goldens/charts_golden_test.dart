import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/core/widgets/charts/app_line_chart.dart';
import 'package:quantachain/core/widgets/charts/candle_chart.dart';
import 'package:quantachain/core/widgets/charts/cluster_graph.dart';
import 'package:quantachain/core/widgets/charts/sparkline.dart';

List<CandleOut> _candles() {
  final now = DateTime.utc(2026, 1, 1);
  return [
    for (var i = 0; i < 80; i++)
      CandleOut(
        t: now.add(Duration(hours: i)),
        o: Decimal.fromInt(100 + i),
        h: Decimal.fromInt(104 + i),
        l: Decimal.fromInt(98 + i),
        c: Decimal.fromInt(102 + i),
        v: Decimal.fromInt(10 + (i * 7) % 23),
      ),
  ];
}

List<AppChartPoint> _points(double base) => [
  for (var i = 0; i < 24; i++)
    AppChartPoint(
      DateTime.utc(2026, 1, 1).add(Duration(hours: i)),
      Decimal.parse((base + (i % 5) * 2.5 + i).toString()),
    ),
];

ClusterGraphOut _graph() => ClusterGraphOut(
  nodes: const [
    WalletGraphNode(
      id: '0x1111111111111111111111111111111111111111',
      label: 'Whale Alpha',
    ),
    WalletGraphNode(
      id: '0x2222222222222222222222222222222222222222',
      label: 'Exchange',
    ),
    WalletGraphNode(id: '0x3333333333333333333333333333333333333333'),
    WalletGraphNode(
      id: '0x4444444444444444444444444444444444444444',
      label: 'DeFi Fund',
    ),
  ],
  edges: [
    WalletGraphEdge(
      source: '0x1111111111111111111111111111111111111111',
      target: '0x2222222222222222222222222222222222222222',
      amountUsd: Decimal.fromInt(120000),
      symbol: 'ETH',
    ),
  ],
  centerAddress: '0x1111111111111111111111111111111111111111',
  totalVolumeUsd: Decimal.fromInt(120000),
);

Widget _frame(Widget child, {required bool dark}) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: dark ? AppTheme.dark() : AppTheme.light(),
  home: Scaffold(
    body: Center(child: SizedBox(width: 366, child: child)),
  ),
);

void main() {
  final charts = <String, Widget Function()>{
    'candle': () => CandleChart(candles: _candles(), height: 300),
    'forecast': () => AppLineChart(
      series: [
        AppLineSeries(
          name: 'Forecast',
          points: _points(100),
          color: const Color(0xFF38BDF8),
          dashed: true,
        ),
      ],
      band: AppBand(
        upper: _points(106),
        lower: _points(94),
        color: const Color(0x2438BDF8),
      ),
      markers: [
        AppVerticalMarker(
          x: _points(100).first.time,
          color: const Color(0xFFFBBF24),
          label: 'Cutoff',
        ),
      ],
      height: 240,
    ),
    'research': () => AppLineChart(
      series: [
        AppLineSeries(
          name: 'Price',
          points: _points(67000),
          color: const Color(0xFF10B981),
        ),
        AppLineSeries(
          name: 'Sentiment',
          points: _points(40),
          color: const Color(0xFF38BDF8),
          axis: AppChartAxis.right,
        ),
      ],
      height: 240,
    ),
    'sentiment': () => AppLineChart(
      series: [
        AppLineSeries(
          name: 'Index',
          points: _points(50),
          color: const Color(0xFF10B981),
        ),
      ],
      minY: 0,
      maxY: 100,
      height: 200,
    ),
    'equity': () => AppLineChart(
      series: [
        AppLineSeries(
          name: 'Equity',
          points: _points(100000),
          color: const Color(0xFF34D399),
          axis: AppChartAxis.right,
        ),
      ],
      height: 200,
    ),
    'sparkline': () => Sparkline(
      values: [
        for (var i = 0; i < 32; i++) Decimal.fromInt(100 + (i * 13) % 40),
      ],
    ),
    'cluster_graph': () => ClusterGraph(graph: _graph()),
  };

  for (final dark in [true, false]) {
    for (final entry in charts.entries) {
      testWidgets('${entry.key} chart golden ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        await tester.pumpWidget(_frame(entry.value(), dark: dark));
        await tester.pump(const Duration(milliseconds: 500));

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/chart_${entry.key}_${dark ? 'dark' : 'light'}.png',
          ),
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
