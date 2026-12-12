import 'dart:math' as math;

import 'package:decimal/decimal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../theme/app_colors.dart';
import 'chart_theme.dart';

/// One time/value point. [value] is a chart value (money is converted from
/// `Decimal` only at this drawing boundary).
class AppChartPoint {
  const AppChartPoint(this.time, this.value);

  final DateTime time;
  final Decimal value;
}

enum AppChartAxis { left, right }

class AppLineSeries {
  const AppLineSeries({
    required this.name,
    required this.color,
    required this.points,
    this.axis = AppChartAxis.left,
    this.dashed = false,
    this.filled = false,
  });

  final String name;
  final Color color;
  final List<AppChartPoint> points;
  final AppChartAxis axis;
  final bool dashed;
  final bool filled;
}

/// A filled uncertainty band between two aligned series.
class AppBand {
  const AppBand({
    required this.upper,
    required this.lower,
    required this.color,
  });

  final List<AppChartPoint> upper;
  final List<AppChartPoint> lower;
  final Color color;
}

/// A vertical marker such as the forecast cutoff.
class AppVerticalMarker {
  const AppVerticalMarker({
    required this.x,
    required this.color,
    required this.label,
  });

  final DateTime x;
  final Color color;
  final String label;
}

/// Shared `fl_chart` line chart used by every line/area chart in the app:
/// website-style grid, axes, tooltip and theme colours.
class AppLineChart extends StatelessWidget {
  const AppLineChart({
    required this.series,
    this.height = 220,
    this.band,
    this.markers = const [],
    this.minY,
    this.maxY,
    this.xLabelFormatter,
    this.leftLabelFormatter,
    this.rightLabelFormatter,
    this.tooltipBuilder,
    this.semanticsLabel,
    this.animate = true,
    super.key,
  });

  final List<AppLineSeries> series;
  final double height;
  final AppBand? band;
  final List<AppVerticalMarker> markers;
  final double? minY;
  final double? maxY;
  final String Function(DateTime time)? xLabelFormatter;
  final String Function(Decimal value)? leftLabelFormatter;

  /// Receives the real (unmapped) value of the right axis.
  final String Function(Decimal value)? rightLabelFormatter;
  final String Function(int index, DateTime time)? tooltipBuilder;
  final String? semanticsLabel;
  final bool animate;

  bool get _hasRightAxis => series.any((s) => s.axis == AppChartAxis.right);

  List<DateTime> get _times {
    final set = <DateTime>{};
    for (final s in series) {
      for (final p in s.points) {
        set.add(p.time);
      }
    }
    for (final p in band?.upper ?? const <AppChartPoint>[]) {
      set.add(p.time);
    }
    for (final p in band?.lower ?? const <AppChartPoint>[]) {
      set.add(p.time);
    }
    final list = set.toList()..sort();
    return list;
  }

  Map<DateTime, Decimal> _mapOf(List<AppChartPoint> points) => {
    for (final p in points) p.time: p.value,
  };

  @override
  Widget build(BuildContext context) {
    final colors = ChartColors.of(context);
    final times = _times;
    if (times.isEmpty) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'No data',
            style: TextStyle(
              fontFamily: 'AzeretMono',
              fontSize: 11,
              color: colors.textMuted,
            ),
          ),
        ),
      );
    }

    final indexOf = <DateTime, int>{
      for (var i = 0; i < times.length; i++) times[i]: i,
    };

    final seriesMaps = [for (final s in series) _mapOf(s.points)];
    final upperMap = _mapOf(band?.upper ?? const []);
    final lowerMap = _mapOf(band?.lower ?? const []);
    final hasLeftAxis =
        series.any((s) => s.axis == AppChartAxis.left) || band != null;

    var leftMin = double.infinity;
    var leftMax = -double.infinity;
    for (var i = 0; i < series.length; i++) {
      if (series[i].axis != AppChartAxis.left) continue;
      for (final v in seriesMaps[i].values) {
        leftMin = math.min(leftMin, v.toDouble());
        leftMax = math.max(leftMax, v.toDouble());
      }
    }
    for (final map in [upperMap, lowerMap]) {
      for (final v in map.values) {
        leftMin = math.min(leftMin, v.toDouble());
        leftMax = math.max(leftMax, v.toDouble());
      }
    }
    if (!leftMin.isFinite) {
      leftMin = 0;
      leftMax = 1;
    }
    final userMinY = minY;
    final userMaxY = maxY;
    if (userMinY != null) leftMin = userMinY;
    if (userMaxY != null) leftMax = userMaxY;
    if (userMinY == null || userMaxY == null) {
      final pad = math.max((leftMax - leftMin) * 0.06, 0.0001);
      if (userMinY == null) leftMin -= pad;
      if (userMaxY == null) leftMax += pad;
    }
    if (leftMax <= leftMin) leftMax = leftMin + 1;

    var rightMin = double.infinity;
    var rightMax = -double.infinity;
    for (var i = 0; i < series.length; i++) {
      if (series[i].axis != AppChartAxis.right) continue;
      for (final v in seriesMaps[i].values) {
        rightMin = math.min(rightMin, v.toDouble());
        rightMax = math.max(rightMax, v.toDouble());
      }
    }
    if (!rightMin.isFinite) {
      rightMin = 0;
      rightMax = 1;
    }
    if (rightMax <= rightMin) rightMax = rightMin + 1;
    final rightSpan = rightMax - rightMin;
    final leftSpan = leftMax - leftMin;

    double mapValue(AppLineSeries s, Decimal v) {
      if (s.axis == AppChartAxis.left) return v.toDouble();
      return leftMin + (v.toDouble() - rightMin) / rightSpan * leftSpan;
    }

    double mapRight(double drawn) =>
        rightMin + (drawn - leftMin) / leftSpan * rightSpan;

    List<FlSpot> spotsFor(AppLineSeries s, Map<DateTime, Decimal> map) => [
      for (final entry in times.indexed)
        if (map[entry.$2] == null)
          FlSpot.nullSpot
        else
          FlSpot(entry.$1.toDouble(), mapValue(s, map[entry.$2]!)),
    ];

    final lineBars = <LineChartBarData>[];
    final bandIndexes = <int>[];
    for (final s in series) {
      lineBars.add(
        LineChartBarData(
          spots: spotsFor(s, _mapOf(s.points)),
          isCurved: true,
          curveSmoothness: 0.2,
          preventCurveOverShooting: true,
          color: s.color,
          barWidth: 2,
          dashArray: s.dashed ? const [5, 5] : null,
          isStrokeCapRound: true,
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(
            show: s.filled,
            color: s.color.withValues(alpha: 0.12),
          ),
        ),
      );
    }
    if (band != null) {
      final upperIdx = lineBars.length;
      lineBars.add(
        LineChartBarData(
          spots: [
            for (final entry in times.indexed)
              if (upperMap[entry.$2] == null)
                FlSpot.nullSpot
              else
                FlSpot(entry.$1.toDouble(), upperMap[entry.$2]!.toDouble()),
          ],
          isCurved: true,
          preventCurveOverShooting: true,
          color: AppExtraColors.transparent,
          barWidth: 0,
          dotData: const FlDotData(show: false),
        ),
      );
      final lowerIdx = lineBars.length;
      lineBars.add(
        LineChartBarData(
          spots: [
            for (final entry in times.indexed)
              if (lowerMap[entry.$2] == null)
                FlSpot.nullSpot
              else
                FlSpot(entry.$1.toDouble(), lowerMap[entry.$2]!.toDouble()),
          ],
          isCurved: true,
          preventCurveOverShooting: true,
          color: AppExtraColors.transparent,
          barWidth: 0,
          dotData: const FlDotData(show: false),
        ),
      );
      bandIndexes.addAll([upperIdx, lowerIdx]);
    }

    final xInterval = math.max(1.0, (times.length - 1) / 4).ceilToDouble();
    final yInterval = _niceInterval(leftSpan / 4);
    final rightInterval = _niceInterval(rightSpan / 4);

    String defaultX(DateTime t) => DateFormat('HH:mm').format(t.toLocal());
    String defaultY(Decimal v) => v.toStringAsFixed(2);

    final xFmt = xLabelFormatter ?? defaultX;
    final leftFmt = leftLabelFormatter ?? defaultY;

    return Semantics(
      label:
          semanticsLabel ??
          'Line chart with ${times.length} points and ${series.length} series',
      child: SizedBox(
        height: height,
        child: RepaintBoundary(
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: math.max(1, times.length - 1).toDouble(),
              minY: leftMin,
              maxY: leftMax,
              clipData: const FlClipData.all(),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: true,
                horizontalInterval: yInterval,
                verticalInterval: xInterval,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: colors.grid,
                  strokeWidth: 1,
                  dashArray: const [3, 3],
                ),
                getDrawingVerticalLine: (_) => FlLine(
                  color: colors.grid,
                  strokeWidth: 1,
                  dashArray: const [3, 3],
                ),
              ),
              borderData: FlBorderData(
                show: true,
                border: Border(
                  left: BorderSide(color: colors.axisBorder),
                  right: _hasRightAxis
                      ? BorderSide(color: colors.axisBorder)
                      : BorderSide.none,
                  bottom: BorderSide(color: colors.axisBorder),
                  top: BorderSide.none,
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: xInterval,
                    getTitlesWidget: (value, meta) {
                      final i = value.round();
                      if (i < 0 || i >= times.length) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        space: 4,
                        child: Text(
                          xFmt(times[i]),
                          style: TextStyle(
                            fontFamily: 'AzeretMono',
                            fontSize: 9,
                            color: colors.axisText,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: hasLeftAxis
                    ? AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 58,
                          interval: yInterval,
                          getTitlesWidget: (value, meta) {
                            final v = Decimal.parse(value.toStringAsFixed(6));
                            return SideTitleWidget(
                              meta: meta,
                              space: 4,
                              child: Text(
                                leftFmt(v),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'AzeretMono',
                                  fontSize: 9,
                                  color: colors.axisText,
                                ),
                              ),
                            );
                          },
                        ),
                      )
                    : const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                rightTitles: _hasRightAxis
                    ? AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 46,
                          interval: rightInterval,
                          getTitlesWidget: (value, meta) {
                            final real = mapRight(value);
                            final formatter = rightLabelFormatter ?? defaultY;
                            return SideTitleWidget(
                              meta: meta,
                              space: 4,
                              child: Text(
                                formatter(
                                  Decimal.parse(real.toStringAsFixed(6)),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'AzeretMono',
                                  fontSize: 9,
                                  color: colors.axisText,
                                ),
                              ),
                            );
                          },
                        ),
                      )
                    : const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
              ),
              betweenBarsData: band == null
                  ? const []
                  : [
                      BetweenBarsData(
                        fromIndex: bandIndexes[0],
                        toIndex: bandIndexes[1],
                        color: band!.color,
                      ),
                    ],
              lineBarsData: lineBars,
              extraLinesData: ExtraLinesData(
                verticalLines: [
                  for (final marker in markers)
                    VerticalLine(
                      x: (indexOf[marker.x] ?? 0).toDouble(),
                      color: marker.color,
                      strokeWidth: 1,
                      dashArray: const [4, 4],
                      label: VerticalLineLabel(
                        show: true,
                        alignment: Alignment.topLeft,
                        padding: const EdgeInsets.only(left: 4, bottom: 2),
                        style: TextStyle(
                          color: marker.color,
                          fontSize: 11,
                          fontFamily: 'AzeretMono',
                        ),
                        labelResolver: (_) => marker.label,
                      ),
                    ),
                ],
              ),
              lineTouchData: LineTouchData(
                enabled: true,
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => colors.tooltipBg,
                  tooltipBorder: BorderSide(color: colors.tooltipBorder),
                  tooltipBorderRadius: BorderRadius.circular(8),
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  maxContentWidth: 220,
                  getTooltipItems: (spots) {
                    if (spots.isEmpty) return const [];
                    final i = spots.first.x.round().clamp(0, times.length - 1);
                    final time = times[i];
                    final text =
                        tooltipBuilder?.call(i, time) ??
                        _defaultTooltip(
                          time: time,
                          series: series,
                          seriesMaps: seriesMaps,
                          upper: upperMap,
                          lower: lowerMap,
                        );
                    return [
                      LineTooltipItem(
                        text,
                        TextStyle(
                          fontFamily: 'AzeretMono',
                          fontSize: 11,
                          color: colors.textPrimary,
                          height: 1.4,
                        ),
                      ),
                      for (var j = 1; j < spots.length; j++)
                        const LineTooltipItem('', TextStyle(fontSize: 0)),
                    ];
                  },
                ),
                getTouchedSpotIndicator: (bar, indexes) => [
                  for (final _ in indexes)
                    TouchedSpotIndicatorData(
                      FlLine(
                        color: colors.crosshair,
                        strokeWidth: 1,
                        dashArray: const [3, 3],
                      ),
                      const FlDotData(show: false),
                    ),
                ],
                getTouchLineStart: (_, _) => 0,
                getTouchLineEnd: (_, _) => double.infinity,
              ),
            ),
            duration: animate
                ? const Duration(milliseconds: 250)
                : Duration.zero,
            curve: Curves.easeOut,
          ),
        ),
      ),
    );
  }

  static String _defaultTooltip({
    required DateTime time,
    required List<AppLineSeries> series,
    required List<Map<DateTime, Decimal>> seriesMaps,
    required Map<DateTime, Decimal> upper,
    required Map<DateTime, Decimal> lower,
  }) {
    final buffer = StringBuffer(DateFormat('MM-dd HH:mm').format(time));
    for (var i = 0; i < series.length; i++) {
      final value = seriesMaps[i][time];
      if (value == null) continue;
      buffer.write('\n${series[i].name}: ${value.toStringAsFixed(2)}');
    }
    if (upper[time] != null) {
      buffer.write('\nUpper: ${upper[time]!.toStringAsFixed(2)}');
    }
    if (lower[time] != null) {
      buffer.write('\nLower: ${lower[time]!.toStringAsFixed(2)}');
    }
    return buffer.toString();
  }

  static double _niceInterval(double raw) {
    if (raw <= 0 || !raw.isFinite) return 1;
    final magnitude = math
        .pow(10, (math.log(raw) / math.ln10).floor())
        .toDouble();
    final normalized = raw / magnitude;
    final nice = normalized <= 1
        ? 1
        : normalized <= 2
        ? 2
        : normalized <= 5
        ? 5
        : 10;
    return nice * magnitude;
  }
}
