import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:swm_chart/swm_chart.dart';

import '../../backend/backend_gateway.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../../features/markets/domain/indicators.dart';
import 'chart_theme.dart';

/// Candlestick + volume chart (TradingView Lightweight Charts port via
/// `swm_chart`), with EMA 9 / EMA 21 / SMA 50 / Bollinger overlays, an OHLC
/// read-out and a crosshair-driven inspector.
class CandleChart extends StatefulWidget {
  const CandleChart({
    required this.candles,
    this.liveCandle,
    this.interval = '1h',
    this.height = 380,
    super.key,
  });

  final List<CandleOut> candles;
  final CandleOut? liveCandle;
  final String interval;
  final double height;

  @override
  State<CandleChart> createState() => CandleChartState();
}

class _Ohlcv {
  const _Ohlcv({
    required this.o,
    required this.h,
    required this.l,
    required this.c,
    required this.v,
  });

  final double o;
  final double h;
  final double l;
  final double c;
  final double v;
}

class CandleChartState extends State<CandleChart> {
  ChartController? _chart;
  CandlestickSeriesApi? _candlesSeries;
  HistogramSeriesApi? _volumeSeries;
  LineSeriesApi? _ema9Series;
  LineSeriesApi? _ema21Series;
  LineSeriesApi? _sma50Series;
  LineSeriesApi? _bollUpperSeries;
  LineSeriesApi? _bollLowerSeries;

  bool _showEma9 = true;
  bool _showEma21 = true;
  bool _showSma50 = false;
  bool _showBoll = false;

  @visibleForTesting
  bool get debugShowEma9 => _showEma9;

  @visibleForTesting
  bool get debugShowEma21 => _showEma21;

  @visibleForTesting
  bool get debugShowSma50 => _showSma50;

  @visibleForTesting
  bool get debugShowBoll => _showBoll;

  @visibleForTesting
  int get debugEma9Length => _ema9Series?.data().length ?? 0;

  @visibleForTesting
  int get debugEma21Length => _ema21Series?.data().length ?? 0;

  @visibleForTesting
  int get debugSma50Length => _sma50Series?.data().length ?? 0;

  @visibleForTesting
  int get debugBollLength => _bollUpperSeries?.data().length ?? 0;

  List<CandleOut> _bars = [];
  _Ohlcv? _hovered;
  AppColors? _lastTokens;
  bool? _lastIsDark;
  late ChartColors _colors;

  /// Latest candle values (live or last history bar).
  _Ohlcv? get _latest {
    if (_bars.isEmpty) return null;
    final b = _bars.last;
    return _Ohlcv(
      o: b.o.toDouble(),
      h: b.h.toDouble(),
      l: b.l.toDouble(),
      c: b.c.toDouble(),
      v: b.v.toDouble(),
    );
  }

  _Ohlcv? get _displayed => _hovered ?? _latest;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final colors = ChartColors.of(context);
    _colors = colors;
    if (_chart == null) {
      _init(colors);
    } else if (_lastTokens != colors.tokens || _lastIsDark != colors.isDark) {
      _applyTheme(colors);
    }
    _lastTokens = colors.tokens;
    _lastIsDark = colors.isDark;
  }

  @override
  void didUpdateWidget(covariant CandleChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_chart == null) return;
    if (oldWidget.candles != widget.candles ||
        oldWidget.interval != widget.interval) {
      _pushData(fit: true);
    } else if (oldWidget.liveCandle != widget.liveCandle) {
      _pushData(fit: false);
    }
  }

  @override
  void dispose() {
    _chart?.unsubscribeCrosshairMove(_onCrosshair);
    _chart?.dispose();
    _chart = null;
    super.dispose();
  }

  int _seconds(DateTime t) => t.toUtc().millisecondsSinceEpoch ~/ 1000;

  void _init(ChartColors colors) {
    final chart = ChartController(options: _chartOptions(colors));
    _chart = chart;

    _candlesSeries = chart.addCandlestickSeries(
      CandlestickSeriesOptions(
        upColor: colors.up,
        downColor: colors.down,
        borderVisible: false,
        wickUpColor: colors.up,
        wickDownColor: colors.down,
        priceLineVisible: false,
      ),
    );
    _volumeSeries = chart.addHistogramSeries(
      const HistogramSeriesOptions(
        priceScaleId: 'volume',
        priceFormat: PriceFormat.volume(),
        lastValueVisible: false,
        priceLineVisible: false,
      ),
    );
    chart
        .priceScale('volume')
        .applyOptions(
          const PriceScaleOptions(
            scaleMargins: ScaleMargins(top: 0.82, bottom: 0),
          ),
        );

    LineSeriesOptions indicatorLine(Color color, {LineStyle? style}) =>
        LineSeriesOptions(
          color: color,
          lineWidth: 1,
          lineStyle: style ?? LineStyle.solid,
          priceLineVisible: false,
          lastValueVisible: false,
          crosshairMarkerVisible: false,
        );

    _ema9Series = chart.addLineSeries(indicatorLine(colors.ema9));
    _ema21Series = chart.addLineSeries(indicatorLine(colors.ema21));
    _sma50Series = chart.addLineSeries(indicatorLine(colors.sma50));
    _bollUpperSeries = chart.addLineSeries(
      indicatorLine(colors.bollinger, style: LineStyle.dashed),
    );
    _bollLowerSeries = chart.addLineSeries(
      indicatorLine(colors.bollinger, style: LineStyle.dashed),
    );

    chart.subscribeCrosshairMove(_onCrosshair);
    _pushData(fit: true);
  }

  ChartOptions _chartOptions(ChartColors colors) => ChartOptions(
    layout: LayoutOptions(
      backgroundColor: colors.background,
      textColor: colors.axisText,
      fontSize: 10,
      fontFamily: 'AzeretMono',
    ),
    grid: GridOptions(
      vertLines: GridLineOptions(color: colors.grid),
      horzLines: GridLineOptions(color: colors.grid),
    ),
    crosshair: CrosshairOptions(
      mode: CrosshairMode.magnet,
      vertLine: CrosshairLineOptions(
        color: colors.crosshair,
        style: LineStyle.dashed,
        labelBackgroundColor: colors.tooltipBg,
      ),
      horzLine: CrosshairLineOptions(
        color: colors.crosshair,
        style: LineStyle.dashed,
        labelBackgroundColor: colors.tooltipBg,
      ),
    ),
    rightPriceScale: PriceScaleOptions(borderColor: colors.axisBorder),
    timeScale: TimeScaleOptions(
      borderColor: colors.axisBorder,
      timeVisible: true,
      secondsVisible: false,
    ),
  );

  void _applyTheme(ChartColors colors) {
    final chart = _chart;
    if (chart == null) return;
    chart.applyOptions(_chartOptions(colors));
    _candlesSeries?.applyOptions(
      CandlestickSeriesOptions(
        upColor: colors.up,
        downColor: colors.down,
        borderVisible: false,
        wickUpColor: colors.up,
        wickDownColor: colors.down,
        priceLineVisible: false,
      ),
    );
    _ema9Series?.applyOptions(LineSeriesOptions(color: colors.ema9));
    _ema21Series?.applyOptions(LineSeriesOptions(color: colors.ema21));
    _sma50Series?.applyOptions(LineSeriesOptions(color: colors.sma50));
    _bollUpperSeries?.applyOptions(
      LineSeriesOptions(color: colors.bollinger, lineStyle: LineStyle.dashed),
    );
    _bollLowerSeries?.applyOptions(
      LineSeriesOptions(color: colors.bollinger, lineStyle: LineStyle.dashed),
    );
    setState(() {});
  }

  void _rebuildBars() {
    final byTime = <int, CandleOut>{};
    for (final c in widget.candles) {
      byTime[_seconds(c.t)] = c;
    }
    final live = widget.liveCandle;
    if (live != null) byTime[_seconds(live.t)] = live;
    final entries = byTime.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    _bars = entries.map((e) => e.value).toList();
  }

  void _pushData({required bool fit}) {
    final candles = _candlesSeries;
    final volume = _volumeSeries;
    if (candles == null || volume == null) return;
    _rebuildBars();

    candles.syncData([
      for (final b in _bars)
        CandlestickData(
          time: _seconds(b.t),
          open: b.o.toDouble(),
          high: b.h.toDouble(),
          low: b.l.toDouble(),
          close: b.c.toDouble(),
        ),
    ]);
    volume.syncData([
      for (final b in _bars)
        HistogramData(
          time: _seconds(b.t),
          value: b.v.toDouble(),
          color: b.c >= b.o ? _colors.volumeUp : _colors.volumeDown,
        ),
    ]);
    _syncIndicators();
    if (fit) _chart?.timeScale().fitContent();
    if (mounted) setState(() {});
  }

  void _syncIndicators() {
    final closes = _bars.map((b) => b.c.toDouble()).toList();
    List<LineData> line(List<double?> values) => [
      for (var i = 0; i < values.length; i++)
        if (values[i] != null)
          LineData(time: _seconds(_bars[i].t), value: values[i]!),
    ];

    _ema9Series?.setData(
      _showEma9 ? line(Indicators.computeEma(closes, 9)) : const [],
    );
    _ema21Series?.setData(
      _showEma21 ? line(Indicators.computeEma(closes, 21)) : const [],
    );
    _sma50Series?.setData(
      _showSma50 ? line(Indicators.computeSma(closes, 50)) : const [],
    );
    if (_showBoll) {
      final boll = Indicators.computeBollinger(closes);
      _bollUpperSeries?.setData(line(boll.upper));
      _bollLowerSeries?.setData(line(boll.lower));
    } else {
      _bollUpperSeries?.setData(const []);
      _bollLowerSeries?.setData(const []);
    }
  }

  void _onCrosshair(ChartEventParams params) {
    final data = params.seriesData[_candlesSeries];
    if (data is OhlcData) {
      final volume = params.seriesData[_volumeSeries];
      setState(() {
        _hovered = _Ohlcv(
          o: data.open.toDouble(),
          h: data.high.toDouble(),
          l: data.low.toDouble(),
          c: data.close.toDouble(),
          v: volume is SingleValueData ? volume.value.toDouble() : 0,
        );
      });
    } else if (params.time == null && _hovered != null) {
      setState(() => _hovered = null);
    }
  }

  void _toggle(String key) {
    setState(() {
      switch (key) {
        case 'ema9':
          _showEma9 = !_showEma9;
        case 'ema21':
          _showEma21 = !_showEma21;
        case 'sma50':
          _showSma50 = !_showSma50;
        case 'boll':
          _showBoll = !_showBoll;
      }
    });
    _syncIndicators();
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final ohlcv = _displayed;
    final isUp = ohlcv == null || ohlcv.c >= ohlcv.o;
    final valueColor = isUp ? colors.up : colors.down;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ohlcv != null)
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              for (final (label, value) in [
                ('O', ohlcv.o),
                ('H', ohlcv.h),
                ('L', ohlcv.l),
                ('C', ohlcv.c),
              ])
                Text.rich(
                  TextSpan(
                    text: '$label ',
                    style: TextStyle(
                      fontFamily: 'AzeretMono',
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colors.textMuted,
                    ),
                    children: [
                      TextSpan(
                        text: formatCurrency(
                          Decimal.parse(value.toStringAsFixed(8)),
                        ),
                        style: TextStyle(color: valueColor),
                      ),
                    ],
                  ),
                ),
              Text(
                'Vol ${formatCompact(Decimal.parse(ohlcv.v.toStringAsFixed(8)))}',
                style: TextStyle(
                  fontFamily: 'AzeretMono',
                  fontSize: 11,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            _IndicatorChip(
              label: 'EMA 9',
              selected: _showEma9,
              color: colors.ema9,
              onTap: () => _toggle('ema9'),
            ),
            _IndicatorChip(
              label: 'EMA 21',
              selected: _showEma21,
              color: colors.ema21,
              onTap: () => _toggle('ema21'),
            ),
            _IndicatorChip(
              label: 'SMA 50',
              selected: _showSma50,
              color: colors.sma50,
              onTap: () => _toggle('sma50'),
            ),
            _IndicatorChip(
              label: 'BOLL',
              selected: _showBoll,
              color: colors.primary,
              onTap: () => _toggle('boll'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: widget.height,
          width: double.infinity,
          child: RepaintBoundary(
            child: SwmChart(
              controller: _chart!,
              semanticsLabel:
                  'Candlestick chart, ${_bars.length} candles, '
                  '${widget.interval} interval',
            ),
          ),
        ),
      ],
    );
  }
}

class _IndicatorChip extends StatelessWidget {
  const _IndicatorChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ChartColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label indicator',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected ? color.withValues(alpha: 0.4) : colors.border,
            ),
            color: selected ? color.withValues(alpha: 0.15) : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'AzeretMono',
              fontSize: 9,
              color: selected ? color : colors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
