import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../backend/backend_gateway.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'app_badge.dart';
import 'data_state_view.dart';

double _d(Decimal value) => value.toDouble();

// --- Candlestick chart ------------------------------------------------------

/// Candlestick + volume chart with EMA(9/21), SMA(50) and Bollinger overlays,
/// mirroring the website's `CandlestickChart` (without the crosshair).
class CandleChartWidget extends StatefulWidget {
  const CandleChartWidget({
    required this.candles,
    this.liveCandle,
    this.height = 380,
    super.key,
  });

  final List<CandleOut> candles;
  final CandleOut? liveCandle;
  final double height;

  @override
  State<CandleChartWidget> createState() => _CandleChartWidgetState();
}

class _CandleChartWidgetState extends State<CandleChartWidget> {
  bool _showEma9 = true;
  bool _showEma21 = true;
  bool _showSma50 = false;
  bool _showBoll = false;

  List<CandleOut> get _bars {
    final byTime = <int, CandleOut>{};
    for (final c in widget.candles) {
      byTime[c.t.millisecondsSinceEpoch] = c;
    }
    final live = widget.liveCandle;
    if (live != null) byTime[live.t.millisecondsSinceEpoch] = live;
    final sorted = byTime.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return sorted.map((e) => e.value).toList();
  }

  static List<double?> _ema(List<CandleOut> bars, int period) {
    if (bars.length < period) return List.filled(bars.length, null);
    final k = 2 / (period + 1);
    var sum = 0.0;
    for (var i = 0; i < period; i++) {
      sum += _d(bars[i].c);
    }
    var ema = sum / period;
    final out = List<double?>.filled(bars.length, null);
    out[period - 1] = ema;
    for (var i = period; i < bars.length; i++) {
      ema = _d(bars[i].c) * k + ema * (1 - k);
      out[i] = ema;
    }
    return out;
  }

  static List<double?> _sma(List<CandleOut> bars, int period) {
    if (bars.length < period) return List.filled(bars.length, null);
    final out = List<double?>.filled(bars.length, null);
    var sum = 0.0;
    for (var i = 0; i < bars.length; i++) {
      sum += _d(bars[i].c);
      if (i >= period) sum -= _d(bars[i - period].c);
      if (i >= period - 1) out[i] = sum / period;
    }
    return out;
  }

  static ({List<double?> upper, List<double?> lower}) _bollinger(
    List<CandleOut> bars, {
    int period = 20,
    double mult = 2,
  }) {
    final upper = List<double?>.filled(bars.length, null);
    final lower = List<double?>.filled(bars.length, null);
    if (bars.length < period) return (upper: upper, lower: lower);
    for (var i = period - 1; i < bars.length; i++) {
      var sum = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        sum += _d(bars[j].c);
      }
      final mean = sum / period;
      var sq = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        final diff = _d(bars[j].c) - mean;
        sq += diff * diff;
      }
      final std = sqrt(sq / period);
      upper[i] = mean + mult * std;
      lower[i] = mean - mult * std;
    }
    return (upper: upper, lower: lower);
  }

  Widget _toggle(String label, bool value, Color color, VoidCallback onTap) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: value ? color.withValues(alpha: 0.4) : c.border,
          ),
          color: value ? color.withValues(alpha: 0.14) : null,
        ),
        child: Text(
          label,
          style: AppText.kicker.copyWith(
            color: value ? color : c.textMuted,
            fontSize: 9,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bars = _bars;
    if (bars.isEmpty) {
      return const DataStateView(
        state: DataStateKind.empty,
        title: 'No candles loaded',
      );
    }
    final latest = bars.last;
    final isUp = latest.c >= latest.o;
    final ohlcColor = isUp ? c.positive : c.negative;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (label, value) in [
              ('O', latest.o),
              ('H', latest.h),
              ('L', latest.l),
              ('C', latest.c),
            ])
              Text.rich(
                TextSpan(
                  text: '$label ',
                  style: AppText.mono.copyWith(
                    color: c.textMuted,
                    fontSize: 11,
                  ),
                  children: [
                    TextSpan(
                      text: value.toStringAsFixed(2),
                      style: TextStyle(color: ohlcColor),
                    ),
                  ],
                ),
              ),
            Text(
              'Vol ${latest.v}',
              style: AppText.mono.copyWith(color: c.textPrimary, fontSize: 11),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            _toggle('EMA 9', _showEma9, c.positive, () {
              setState(() => _showEma9 = !_showEma9);
            }),
            _toggle('EMA 21', _showEma21, c.warning, () {
              setState(() => _showEma21 = !_showEma21);
            }),
            _toggle('SMA 50', _showSma50, c.info, () {
              setState(() => _showSma50 = !_showSma50);
            }),
            _toggle('BOLL', _showBoll, c.accentText, () {
              setState(() => _showBoll = !_showBoll);
            }),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) => RepaintBoundary(
              child: CustomPaint(
                painter: _CandlePainter(
                  bars: bars,
                  colors: c,
                  width: constraints.maxWidth,
                  showEma9: _showEma9,
                  showEma21: _showEma21,
                  showSma50: _showSma50,
                  showBoll: _showBoll,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CandlePainter extends CustomPainter {
  _CandlePainter({
    required this.bars,
    required this.colors,
    required this.width,
    required this.showEma9,
    required this.showEma21,
    required this.showSma50,
    required this.showBoll,
  });

  final List<CandleOut> bars;
  final AppColors colors;
  final double width;
  final bool showEma9;
  final bool showEma21;
  final bool showSma50;
  final bool showBoll;

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;

    final priceHeight = size.height * 0.8;
    final volumeTop = size.height * 0.84;
    var minPrice = _d(bars.first.l);
    var maxPrice = _d(bars.first.h);
    var maxVol = 0.0;
    for (final b in bars) {
      minPrice = min(minPrice, _d(b.l));
      maxPrice = max(maxPrice, _d(b.h));
      maxVol = max(maxVol, _d(b.v));
    }
    final span = max(maxPrice - minPrice, 1e-9);
    final step = size.width / bars.length;
    final bodyWidth = max(1.0, min(step * 0.62, 8.0));

    double yFor(double price) =>
        4 + (1 - (price - minPrice) / span) * (priceHeight - 8);

    // Grid lines.
    final gridPaint = Paint()
      ..color = colors.gridLine
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = 4 + (priceHeight - 8) * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Volume bars.
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final up = b.c >= b.o;
      final h = maxVol == 0
          ? 0.0
          : _d(b.v) / maxVol * (size.height - volumeTop);
      final rect = Rect.fromLTWH(
        i * step + (step - bodyWidth) / 2,
        size.height - h,
        bodyWidth,
        h,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = (up ? colors.accentText : colors.negative).withValues(
            alpha: 0.28,
          ),
      );
    }

    // Candles.
    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final up = b.c >= b.o;
      final color = up ? colors.positive : colors.negative;
      final x = i * step + step / 2;
      final highY = yFor(_d(b.h));
      final lowY = yFor(_d(b.l));
      final openY = yFor(_d(b.o));
      final closeY = yFor(_d(b.c));
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1;
      canvas.drawLine(Offset(x, highY), Offset(x, lowY), paint);
      final bodyTop = min(openY, closeY);
      final bodyBottom = max(openY, closeY);
      canvas.drawRect(
        Rect.fromLTRB(
          x - bodyWidth / 2,
          bodyTop,
          x + bodyWidth / 2,
          max(bodyBottom, bodyTop + 1),
        ),
        paint,
      );
    }

    void drawLine(List<double?> values, Color color) {
      final path = Path();
      var started = false;
      for (var i = 0; i < values.length; i++) {
        final v = values[i];
        if (v == null) continue;
        final x = i * step + step / 2;
        final y = yFor(v);
        if (!started) {
          path.moveTo(x, y);
          started = true;
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

    if (showEma9) {
      drawLine(
        _CandleChartWidgetState._ema(bars, 9),
        AppExtraColors.chartEmaFast,
      );
    }
    if (showEma21) {
      drawLine(
        _CandleChartWidgetState._ema(bars, 21),
        AppExtraColors.chartEmaSlow,
      );
    }
    if (showSma50) {
      drawLine(_CandleChartWidgetState._sma(bars, 50), AppExtraColors.chartSma);
    }
    if (showBoll) {
      final boll = _CandleChartWidgetState._bollinger(bars);
      drawLine(boll.upper, colors.accentText.withValues(alpha: 0.45));
      drawLine(boll.lower, colors.accentText.withValues(alpha: 0.45));
    }
  }

  @override
  bool shouldRepaint(covariant _CandlePainter old) =>
      old.bars != bars ||
      old.colors != colors ||
      old.width != width ||
      old.showEma9 != showEma9 ||
      old.showEma21 != showEma21 ||
      old.showSma50 != showSma50 ||
      old.showBoll != showBoll;
}

// --- Multi-series line chart ------------------------------------------------

class ChartPoint {
  const ChartPoint(this.t, this.value);
  final DateTime t;
  final Decimal value;
}

class ChartSeries {
  const ChartSeries({
    required this.name,
    required this.points,
    required this.color,
    this.filled = false,
  });

  final String name;
  final List<ChartPoint> points;
  final Color color;
  final bool filled;
}

/// Simple multi-series line chart (recharts replacement).
class MultiLineChart extends StatelessWidget {
  const MultiLineChart({
    required this.series,
    this.height = 220,
    this.independentAxes = false,
    this.showLegend = true,
    this.showGrid = true,
    super.key,
  });

  final List<ChartSeries> series;
  final double height;
  final bool independentAxes;
  final bool showLegend;
  final bool showGrid;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final visible = series.where((s) => s.points.length >= 2).toList();
    if (visible.isEmpty) {
      return const DataStateView(
        state: DataStateKind.empty,
        title: 'Not enough data to chart',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showLegend) ...[
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final s in visible)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: s.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      s.name,
                      style: AppText.captionSmall.copyWith(color: c.textMuted),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: height,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _LinePainter(
                series: visible,
                colors: c,
                independentAxes: independentAxes,
                showGrid: showGrid,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.series,
    required this.colors,
    required this.independentAxes,
    required this.showGrid,
  });

  final List<ChartSeries> series;
  final AppColors colors;
  final bool independentAxes;
  final bool showGrid;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 6.0;
    final h = size.height - pad * 2;

    if (showGrid) {
      final grid = Paint()
        ..color = colors.gridLine
        ..strokeWidth = 1;
      for (var i = 0; i <= 4; i++) {
        final y = pad + h * i / 4;
        canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      }
    }

    var globalMin = double.infinity;
    var globalMax = -double.infinity;
    for (final s in series) {
      for (final p in s.points) {
        globalMin = min(globalMin, _d(p.value));
        globalMax = max(globalMax, _d(p.value));
      }
    }
    if (!globalMin.isFinite || !globalMax.isFinite) return;
    final globalSpan = max(globalMax - globalMin, 1e-9);

    for (final s in series) {
      var minV = globalMin;
      var maxV = globalMax;
      var span = globalSpan;
      if (independentAxes) {
        minV = s.points.map((p) => _d(p.value)).reduce(min);
        maxV = s.points.map((p) => _d(p.value)).reduce(max);
        span = max(maxV - minV, 1e-9);
      }
      final path = Path();
      for (var i = 0; i < s.points.length; i++) {
        final x = size.width * i / max(s.points.length - 1, 1);
        final y = pad + (1 - (_d(s.points[i].value) - minV) / span) * h;
        if (i == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      if (s.filled) {
        final area = Path.from(path)
          ..lineTo(size.width, pad + h)
          ..lineTo(0, pad + h)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                s.color.withValues(alpha: 0.28),
                s.color.withValues(alpha: 0),
              ],
            ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = s.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.series != series ||
      old.colors != colors ||
      old.independentAxes != independentAxes;
}

/// Compact area sparkline used in the Home hero card.
class SparklineChart extends StatelessWidget {
  const SparklineChart({
    required this.values,
    this.height = 112,
    this.color,
    super.key,
  });

  final List<Decimal> values;
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lineColor = color ?? c.primary;
    if (values.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'Loading live curve…',
            style: AppText.mono.copyWith(color: c.textMuted, fontSize: 11),
          ),
        ),
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SparkPainter(
            values: values.map(_d).toList(),
            lineColor: lineColor,
            dotColor: c.accentText,
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.values,
    required this.lineColor,
    required this.dotColor,
  });

  final List<double> values;
  final Color lineColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final minV = values.reduce(min);
    final maxV = values.reduce(max);
    final span = max(maxV - minV, 1e-9);
    const padY = 8.0;
    final h = size.height - padY * 2;
    final path = Path();
    Offset? last;
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = padY + (1 - (values[i] - minV) / span) * h;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      last = Offset(x, y);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.28),
            lineColor.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (last != null) {
      canvas.drawCircle(last, 4, Paint()..color = dotColor);
    }
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      old.values != values || old.lineColor != lineColor;
}

// --- Allocation donut -------------------------------------------------------

class DonutSlice {
  const DonutSlice({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final Decimal value;
  final Color color;
}

class DonutChart extends StatelessWidget {
  const DonutChart({
    required this.slices,
    this.size = 160,
    this.centerLabel,
    this.centerValue,
    super.key,
  });

  final List<DonutSlice> slices;
  final double size;
  final String? centerLabel;
  final String? centerValue;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = slices.fold(Decimal.zero, (sum, s) => sum + s.value);
    if (slices.isEmpty || total <= Decimal.zero) {
      return const DataStateView(
        state: DataStateKind.empty,
        title: 'No allocation data',
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(slices: slices, total: total),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerValue ?? '',
                style: AppText.mono.copyWith(
                  color: c.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                centerLabel ?? '',
                style: AppText.captionSmall.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.slices, required this.total});

  final List<DonutSlice> slices;
  final Decimal total;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - 6,
    );
    var start = -pi / 2;
    for (final slice in slices) {
      final sweep = _d(slice.value) / _d(total) * pi * 2;
      canvas.drawArc(
        rect,
        start,
        max(sweep - 0.02, 0),
        false,
        Paint()
          ..color = slice.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeCap = StrokeCap.butt,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.slices != slices || old.total != total;
}

// --- Order book & trade tape ------------------------------------------------

class OrderBookView extends StatelessWidget {
  const OrderBookView({
    required this.depth,
    this.levels = 10,
    this.onPriceTap,
    super.key,
  });

  final MarketDepthOut depth;
  final int levels;
  final ValueChanged<Decimal>? onPriceTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final asks = depth.asks.take(levels).toList();
    final bids = depth.bids.take(levels).toList();
    final maxAsk = asks.fold(0.0, (m, a) => max(m, _d(a.amount)));
    final maxBid = bids.fold(0.0, (m, b) => max(m, _d(b.amount)));
    final totalBid = bids.fold(Decimal.zero, (s, b) => s + b.amount);
    final totalAsk = asks.fold(Decimal.zero, (s, a) => s + a.amount);
    final pressure = totalBid + totalAsk > Decimal.zero
        ? _d(totalBid) / _d(totalBid + totalAsk) * 100
        : 50.0;

    Widget row(MarketDepthLevel level, bool isAsk, double maxAmount) {
      final pct = maxAmount <= 0 ? 0.0 : _d(level.amount) / maxAmount;
      final color = isAsk ? c.negative : c.accentText;
      return InkWell(
        onTap: onPriceTap == null ? null : () => onPriceTap!(level.price),
        child: Stack(
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerRight,
                child: FractionallySizedBox(
                  widthFactor: pct.clamp(0.0, 1.0),
                  child: Container(
                    color: (isAsk ? c.dangerSoft : c.accentSoft),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      level.price.toStringAsFixed(2),
                      style: AppText.mono.copyWith(color: color, fontSize: 10),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      level.amount.toStringAsFixed(4),
                      textAlign: TextAlign.right,
                      style: AppText.mono.copyWith(
                        color: c.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      _compact(level.price * level.amount),
                      textAlign: TextAlign.right,
                      style: AppText.mono.copyWith(
                        color: c.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Bids ${pressure.toStringAsFixed(0)}%',
              style: AppText.kicker.copyWith(color: c.accentText),
            ),
            const Spacer(),
            Text(
              'Asks ${(100 - pressure).toStringAsFixed(0)}%',
              style: AppText.kicker.copyWith(color: c.negative),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Row(
            children: [
              Expanded(
                flex: pressure.round().clamp(1, 99),
                child: Container(height: 5, color: c.primary),
              ),
              Expanded(
                flex: (100 - pressure).round().clamp(1, 99),
                child: Container(height: 5, color: c.dangerSoft),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Price',
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ),
            Expanded(
              child: Text(
                'Size',
                textAlign: TextAlign.right,
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ),
            Expanded(
              child: Text(
                'Total',
                textAlign: TextAlign.right,
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ),
          ],
        ),
        for (final ask in asks.reversed) row(ask, true, maxAsk),
        Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: c.rail,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _currency(depth.mid ?? depth.bestBid ?? Decimal.zero),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.mono.copyWith(
                    color: c.accentText,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  depth.spreadPct == null
                      ? '-'
                      : 'Spread ${depth.spreadPct!.toStringAsFixed(4)}%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.captionSmall.copyWith(color: c.textMuted),
                ),
              ),
            ],
          ),
        ),
        for (final bid in bids) row(bid, false, maxBid),
      ],
    );
  }
}

class TradeTapeView extends StatelessWidget {
  const TradeTapeView({required this.trades, super.key});

  final List<BinanceTrade> trades;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (trades.isEmpty) {
      return const DataStateView(
        state: DataStateKind.loading,
        title: 'Connecting trade tape…',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Price',
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ),
            Expanded(
              child: Text(
                'Size',
                textAlign: TextAlign.right,
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ),
            Expanded(
              child: Text(
                'Time',
                textAlign: TextAlign.right,
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        for (final t in trades.take(30))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t.price.toStringAsFixed(2),
                    style: AppText.mono.copyWith(
                      color: t.isSell ? c.negative : c.accentText,
                      fontSize: 10,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    t.qty.toStringAsFixed(4),
                    textAlign: TextAlign.right,
                    style: AppText.mono.copyWith(
                      color: c.textSecondary,
                      fontSize: 10,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${t.time.toUtc().hour.toString().padLeft(2, '0')}:'
                    '${t.time.toUtc().minute.toString().padLeft(2, '0')}:'
                    '${t.time.toUtc().second.toString().padLeft(2, '0')}',
                    textAlign: TextAlign.right,
                    style: AppText.mono.copyWith(
                      color: c.textMuted,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String _currency(Decimal v) => '\$${v.toStringAsFixed(2)}';

String _compact(Decimal v) {
  final d = _d(v);
  if (d.abs() >= 1e9) return '\$${(d / 1e9).toStringAsFixed(2)}B';
  if (d.abs() >= 1e6) return '\$${(d / 1e6).toStringAsFixed(2)}M';
  if (d.abs() >= 1e3) return '\$${(d / 1e3).toStringAsFixed(2)}K';
  return '\$${d.toStringAsFixed(2)}';
}

/// Small metric tile used across dashboards.
class MetricTile extends StatelessWidget {
  const MetricTile({
    required this.label,
    required this.value,
    this.valueColor,
    this.subtitle,
    super.key,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.rail,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.kicker.copyWith(color: c.textMuted, fontSize: 9),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: AppText.mono.copyWith(
              color: valueColor ?? c.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: AppText.captionSmall.copyWith(color: c.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// A labeled row with a small pill on the right, used for alerts / sessions.
class InfoRow extends StatelessWidget {
  const InfoRow({
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppText.body.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppText.captionSmall.copyWith(color: c.textMuted),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Horizontal scrollable table-like row header.
class TableHeader extends StatelessWidget {
  const TableHeader({required this.cells, this.flex = const [], super.key});

  final List<String> cells;
  final List<int> flex;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        for (var i = 0; i < cells.length; i++)
          Expanded(
            flex: i < flex.length ? flex[i] : 1,
            child: Text(
              cells[i],
              textAlign: i == 0 ? TextAlign.left : TextAlign.right,
              style: AppText.kicker.copyWith(color: c.textMuted, fontSize: 9),
            ),
          ),
      ],
    );
  }
}

/// A cell row matching [TableHeader].
class TableRowView extends StatelessWidget {
  const TableRowView({
    required this.cells,
    this.flex = const [],
    this.colors = const [],
    this.onTap,
    super.key,
  });

  final List<String> cells;
  final List<int> flex;
  final List<Color?> colors;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++)
              Expanded(
                flex: i < flex.length ? flex[i] : 1,
                child: Text(
                  cells[i],
                  textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.mono.copyWith(
                    color: i < colors.length
                        ? (colors[i] ?? c.textSecondary)
                        : c.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Simple pill used for filter/indicator choices inside cards.
class MiniPill extends StatelessWidget {
  const MiniPill({
    required this.label,
    this.selected = false,
    this.onTap,
    this.color,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = color ?? c.accentText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? tone.withValues(alpha: 0.14) : c.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? tone.withValues(alpha: 0.5) : c.border,
          ),
        ),
        child: Text(
          label,
          style: AppText.kicker.copyWith(
            color: selected ? tone : c.textSecondary,
            fontSize: 9,
            letterSpacing: 0.3,
          ),
        ),
      ),
    );
  }
}

/// Badge helper for a severity string.
AppBadgeTone toneForSeverity(String severity) {
  final s = severity.toLowerCase();
  if (s.contains('critical') || s.contains('high') || s.contains('danger')) {
    return AppBadgeTone.danger;
  }
  if (s.contains('medium') || s.contains('warning') || s.contains('fair')) {
    return AppBadgeTone.warning;
  }
  if (s.contains('low') || s.contains('good') || s.contains('success')) {
    return AppBadgeTone.success;
  }
  if (s.contains('info')) return AppBadgeTone.info;
  return AppBadgeTone.neutral;
}
