import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_colors.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/core/widgets/charts/app_line_chart.dart';
import 'package:quantachain/core/widgets/charts/candle_chart.dart';
import 'package:quantachain/core/widgets/charts/chart_theme.dart';
import 'package:quantachain/core/widgets/charts/cluster_graph.dart';
import 'package:quantachain/core/widgets/charts/sparkline.dart';
import 'package:swm_chart/swm_chart.dart';

List<CandleOut> _candles({int count = 60}) {
  final now = DateTime.utc(2026, 1, 1);
  return [
    for (var i = 0; i < count; i++)
      CandleOut(
        t: now.add(Duration(hours: i)),
        o: Decimal.fromInt(100 + i),
        h: Decimal.fromInt(104 + i),
        l: Decimal.fromInt(98 + i),
        c: Decimal.fromInt(102 + i),
        v: Decimal.fromInt(10 + i),
      ),
  ];
}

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

Widget _wrap(Widget child, {bool dark = true}) => ProviderScope(
  child: MaterialApp(
    theme: dark ? AppTheme.dark() : AppTheme.light(),
    home: Scaffold(
      body: Padding(padding: const EdgeInsets.all(12), child: child),
    ),
  ),
);

bool _hasText(WidgetTester tester, String needle) => tester
    .widgetList<Text>(find.byType(Text))
    .any((t) => (t.textSpan?.toPlainText() ?? t.data ?? '').contains(needle));

String _allText(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.textSpan?.toPlainText() ?? t.data ?? '')
    .join('|');

void main() {
  group('CandleChart', () {
    testWidgets('OHLC read-out shows the latest candle', (tester) async {
      final candles = _candles();
      await tester.pumpWidget(
        _wrap(CandleChart(candles: candles, height: 280)),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final last = candles.last;
      expect(_hasText(tester, 'O '), isTrue);
      expect(_hasText(tester, 'C '), isTrue);
      expect(
        _hasText(tester, '\$${last.c.toStringAsFixed(2)}'),
        isTrue,
        reason: 'Expected the close of the latest candle in the read-out.',
      );

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('EMA 9 / EMA 21 chips are on by default and toggle series', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(CandleChart(candles: _candles(), height: 280)),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final state = tester.state<CandleChartState>(find.byType(CandleChart));
      expect(state.debugShowEma9, isTrue);
      expect(state.debugShowEma21, isTrue);
      expect(state.debugShowSma50, isFalse);
      expect(state.debugShowBoll, isFalse);
      expect(state.debugEma9Length, greaterThan(0));
      expect(state.debugEma21Length, greaterThan(0));
      expect(state.debugSma50Length, 0);
      expect(state.debugBollLength, 0);

      await tester.tap(find.text('EMA 9'));
      await tester.pump();
      expect(state.debugShowEma9, isFalse);
      expect(state.debugEma9Length, 0);
      expect(state.debugEma21Length, greaterThan(0));

      await tester.tap(find.text('SMA 50'));
      await tester.pump();
      expect(state.debugShowSma50, isTrue);
      expect(state.debugSma50Length, greaterThan(0));

      await tester.tap(find.text('BOLL'));
      await tester.pump();
      expect(state.debugShowBoll, isTrue);
      expect(state.debugBollLength, greaterThan(0));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('crosshair drag updates the OHLC read-out', (tester) async {
      await tester.pumpWidget(
        _wrap(CandleChart(candles: _candles(), height: 280)),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final before = _allText(tester);

      final chartCenter = tester.getCenter(find.byType(SwmChart));
      final gesture = await tester.startGesture(chartCenter);
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(-80, 0));
      await tester.pump(const Duration(milliseconds: 100));

      expect(_allText(tester), isNot(before));

      await gesture.up();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('AppLineChart', () {
    List<AppChartPoint> points() => [
      for (var i = 0; i < 12; i++)
        AppChartPoint(
          DateTime.utc(2026, 1, 1).add(Duration(hours: i)),
          Decimal.fromInt(100 + i * 3),
        ),
    ];

    testWidgets('forecast chart has a band and a cutoff marker', (
      tester,
    ) async {
      final data = points();
      await tester.pumpWidget(
        _wrap(
          AppLineChart(
            series: [
              AppLineSeries(name: 'Forecast', points: data, color: Colors.blue),
            ],
            band: AppBand(
              upper: data,
              lower: data,
              color: Colors.blue.withValues(alpha: 0.14),
            ),
            markers: [
              AppVerticalMarker(
                x: data.first.time,
                color: Colors.amber,
                label: 'Cutoff',
              ),
            ],
            height: 220,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      final chart = tester.widget<LineChart>(find.byType(LineChart));
      expect(chart.data.betweenBarsData, isNotEmpty);
      final line = chart.data.extraLinesData.verticalLines.single;
      expect(line.label.labelResolver(line), 'Cutoff');

      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('renders in dark and light with theme colours', (tester) async {
      for (final dark in [true, false]) {
        await tester.pumpWidget(
          _wrap(
            AppLineChart(
              series: [
                AppLineSeries(
                  name: 'Index',
                  points: points(),
                  color: dark
                      ? AppColors.dark.primary
                      : AppColors.light.primary,
                ),
              ],
              height: 200,
            ),
            dark: dark,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);

        final context = tester.element(find.byType(AppLineChart));
        final chartColors = ChartColors.of(context);
        expect(
          chartColors.primary,
          dark ? AppColors.dark.primary : AppColors.light.primary,
        );
        final chart = tester.widget<LineChart>(find.byType(LineChart));
        expect(
          chart.data.lineBarsData.first.color,
          dark ? AppColors.dark.primary : AppColors.light.primary,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('CustomPainter charts', () {
    testWidgets('sparkline renders in both themes', (tester) async {
      final values = [
        for (var i = 0; i < 20; i++) Decimal.fromInt(100 + (i % 5) * 4),
      ];
      for (final dark in [true, false]) {
        await tester.pumpWidget(_wrap(Sparkline(values: values), dark: dark));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final context = tester.element(find.byType(Sparkline));
        expect(
          ChartColors.of(context).primary,
          dark ? AppColors.dark.primary : AppColors.light.primary,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('cluster graph renders and reports semantics in both themes', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final dark in [true, false]) {
        await tester.pumpWidget(
          _wrap(ClusterGraph(graph: _graph()), dark: dark),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          find.bySemanticsLabel(RegExp('Observed wallet transfer graph')),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
      handle.dispose();
    });
  });
}
