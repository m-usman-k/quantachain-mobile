import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/charts/candle_chart.dart';
import '../../../core/widgets/widgets.dart';

class MarketsScreen extends ConsumerStatefulWidget {
  const MarketsScreen({super.key});

  @override
  ConsumerState<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends ConsumerState<MarketsScreen> {
  static const _intervals = ['1m', '5m', '15m', '1h', '4h', '1d'];
  static const _tabs = ['hot', 'gainers', 'losers', 'volume', 'new'];
  static const _quickPairs = ['BTC', 'ETH', 'SOL', 'BNB', 'XRP'];

  String _symbol = 'BTC';
  String _interval = '1h';
  String _tab = 'hot';
  String _bookTab = 'book';
  String _search = '';

  List<AssetRow> _assets = [];
  Map<String, BinanceLiveTicker> _tickers = {};
  List<CandleOut> _candles = [];
  CandleOut? _liveCandle;
  TechnicalIndicatorsOut? _indicators;
  MarketDepthOut? _depth;
  List<BinanceTrade> _trades = [];

  bool _loading = true;
  Failure? _error;
  DateTime _now = DateTime.now().toUtc();

  StreamSubscription<Map<String, BinanceLiveTicker>>? _tickerSub;
  StreamSubscription<CandleOut>? _klineSub;
  StreamSubscription<MarketDepthOut>? _depthSub;
  StreamSubscription<List<BinanceTrade>>? _tradeSub;
  Timer? _clock;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now().toUtc());
    });
    _load();
    _subscribeStreams();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _tickerSub?.cancel();
    _klineSub?.cancel();
    _depthSub?.cancel();
    _tradeSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final gateway = _gateway;
    final assetRows = await gateway.getMarketAssets(tab: _tab, limit: 25);
    final candleRows = await gateway
        .fetchBinanceKlines(_symbol, _interval, limit: 200)
        .then((rows) async {
          if (rows.isNotEmpty) return rows;
          return (await gateway.getMarketCandles(
                _symbol,
                interval: _interval,
                limit: 150,
              )).valueOrNull ??
              const <CandleOut>[];
        })
        .catchError((Object _) async {
          final fallback = await gateway.getMarketCandles(
            _symbol,
            interval: _interval,
            limit: 150,
          );
          return fallback.valueOrNull ?? const <CandleOut>[];
        });
    final indicators = await gateway.getMarketIndicators(
      _symbol,
      interval: _interval,
    );
    MarketDepthOut? depth;
    try {
      depth = await gateway.fetchBinanceDepth(_symbol, limit: 20);
    } catch (_) {
      depth = (await gateway.getMarketDepth(_symbol)).valueOrNull;
    }
    final symbols = {
      _symbol,
      ...assetRows.valueOrNull?.map(
            (a) => BinanceMarketData.baseSymbolFromPair(a.symbol),
          ) ??
          <String>[],
    }.toList();
    final tickers = await gateway.fetchBinanceTickers24h(symbols);

    if (!mounted) return;
    setState(() {
      _assets = assetRows.valueOrNull ?? [];
      _candles = candleRows;
      _indicators = indicators.valueOrNull;
      _depth = depth;
      _tickers = tickers;
      _loading = false;
      _error = assetRows.errorOrNull;
    });
    _subscribeStreams();
  }

  void _subscribeStreams() {
    final gateway = _gateway;
    _tickerSub?.cancel();
    _klineSub?.cancel();
    _depthSub?.cancel();
    _tradeSub?.cancel();

    final symbols = {
      _symbol,
      ..._quickPairs,
      ..._assets.map((a) => BinanceMarketData.baseSymbolFromPair(a.symbol)),
    }.toList();
    _tickerSub = gateway.binanceTickerStream(symbols).listen((tickers) {
      if (!mounted) return;
      setState(() => _tickers = {..._tickers, ...tickers});
    });
    _klineSub = gateway.binanceKlineStream(_symbol, _interval).listen((candle) {
      if (!mounted) return;
      setState(() => _liveCandle = candle);
    });
    _depthSub = gateway.binanceDepthStream(_symbol, levels: 20).listen((depth) {
      if (!mounted) return;
      setState(() => _depth = depth);
    });
    _tradeSub = gateway.binanceTradeStream(_symbol, maxTrades: 22).listen((
      trades,
    ) {
      if (!mounted) return;
      setState(() => _trades = trades);
    });
  }

  Future<void> _selectSymbol(String symbol) async {
    setState(() {
      _symbol = symbol;
      _liveCandle = null;
      _trades = [];
    });
    await _reloadChart();
  }

  Future<void> _selectInterval(String interval) async {
    setState(() {
      _interval = interval;
      _liveCandle = null;
    });
    await _reloadChart();
  }

  Future<void> _reloadChart() async {
    final gateway = _gateway;
    final rows = await gateway
        .fetchBinanceKlines(_symbol, _interval, limit: 200)
        .catchError((Object _) => <CandleOut>[]);
    final indicators = await gateway.getMarketIndicators(
      _symbol,
      interval: _interval,
    );
    if (!mounted) return;
    setState(() {
      _candles = rows;
      _indicators = indicators.valueOrNull;
    });
    _subscribeStreams();
  }

  List<AssetRow> get _filteredAssets {
    final query = _search.toLowerCase();
    final rows = _assets.isEmpty ? <AssetRow>[] : _assets;
    if (query.isEmpty) return rows;
    return rows
        .where(
          (a) =>
              a.symbol.toLowerCase().contains(query) ||
              a.name.toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ticker = _tickers[_symbol];
    final activeAsset = _assets.where((a) => a.symbol == _symbol).firstOrNull;
    final latestCandle = _liveCandle ?? _candles.lastOrNull;
    final displayPrice = latestCandle?.c ?? ticker?.price ?? activeAsset?.price;
    final displayChange = ticker?.change24hPct ?? activeAsset?.change24hPct;
    final displayHigh = ticker?.high24h ?? activeAsset?.high24h;
    final displayLow = ticker?.low24h ?? activeAsset?.low24h;
    final displayVolume = ticker?.volume24h ?? activeAsset?.volume24h;
    final lastEvent = ticker?.updatedAt ?? latestCandle?.t;
    final stale = isMarketStale(lastEvent, now: _now);
    final gapCount = detectCandleGaps(_candles, _interval);

    return AppScaffold(
      title: 'Markets',
      subtitle: 'Binance spot · live order book & technicals',
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            padding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final s in _quickPairs)
                              Padding(
                                padding: const EdgeInsets.only(right: 4),
                                child: MiniPill(
                                  label: '$s/USDT',
                                  selected: _symbol == s,
                                  onTap: () => _selectSymbol(s),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    StatusPill(
                      status: stale ? StatusKind.stale : StatusKind.live,
                      label: stale ? 'Reconnecting' : 'Binance Live',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        formatCurrency(displayPrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.heroNumber.copyWith(
                          fontSize: 24,
                          color: c.accentText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ChangeText(displayChange, fontSize: 12),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Binance Spot · Direct',
                  style: AppText.kicker.copyWith(color: c.textMuted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: MetricTile(
                        label: '24h High',
                        value: formatCurrency(displayHigh),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: MetricTile(
                        label: '24h Low',
                        value: formatCurrency(displayLow),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: MetricTile(
                        label: '24h Volume',
                        value: formatUsdCompact(displayVolume),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (gapCount > 0) ...[
            const SizedBox(height: 10),
            DataStateView(
              state: DataStateKind.partial,
              title:
                  '$gapCount missing interval(s) in $_interval candle series',
              message: 'Unrecovered candle gaps remain flagged.',
            ),
          ],
          const SizedBox(height: 12),
          AppCard(
            title: '$_symbol/USDT Candlestick Chart',
            subtitle: latestCandle == null
                ? null
                : '${latestCandle.closed ? 'Closed' : 'Live Bar'} · '
                      '${formatUtcDate(latestCandle.t)}',
            action: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedTabs(
                tabs: _intervals,
                selected: _interval,
                onSelected: (iv) => _selectInterval(iv),
              ),
            ),
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading candles…',
                  )
                : _candles.isEmpty
                ? DataStateView(
                    state: DataStateKind.empty,
                    title: 'No candles loaded for this interval',
                    onRetry: _load,
                  )
                : CandleChart(
                    candles: _candles,
                    liveCandle: _liveCandle,
                    interval: _interval,
                    height: 320,
                  ),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: _bookTab == 'book' ? 'Order Book' : 'Live Trades',
            subtitle: _depth == null
                ? null
                : '${_depth!.pair} · ${_depth!.source}',
            action: SegmentedTabs(
              tabs: const ['book', 'trades'],
              selected: _bookTab,
              onSelected: (tab) => setState(() => _bookTab = tab),
            ),
            child: _bookTab == 'book'
                ? (_depth == null
                      ? const DataStateView(
                          state: DataStateKind.empty,
                          title: 'Order book depth unavailable',
                        )
                      : OrderBookView(depth: _depth!))
                : TradeTapeView(trades: _trades),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: 'Technical Indicators',
            subtitle: '$_symbol/USDT · $_interval',
            action: _indicators == null
                ? null
                : AppBadge(
                    _indicators!.signalSummary,
                    tone: toneForSeverity(_indicators!.signalSummary),
                  ),
            child: _indicators == null
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'Indicators unavailable',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: MetricTile(
                              label: 'RSI (14)',
                              value:
                                  _indicators!.indicators.rsi14
                                      ?.toStringAsFixed(2) ??
                                  '-',
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: MetricTile(
                              label: 'SMA (20)',
                              value: formatCurrency(
                                _indicators!.indicators.sma20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: MetricTile(
                              label: 'EMA (50)',
                              value: formatCurrency(
                                _indicators!.indicators.ema50,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: MetricTile(
                              label: 'MACD Line',
                              value:
                                  _indicators!.indicators.macdLine
                                      ?.toStringAsFixed(4) ??
                                  '-',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      MetricTile(
                        label: '24h Volatility',
                        value: _indicators!.indicators.volatility24hPct == null
                            ? '-'
                            : '${_indicators!.indicators.volatility24hPct!.toStringAsFixed(2)}%',
                      ),
                      if (_indicators!.reasons.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final reason in _indicators!.reasons)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '• ',
                                  style: AppText.caption.copyWith(
                                    color: c.textMuted,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    reason,
                                    style: AppText.caption.copyWith(
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: 'All Tracked Markets',
            action: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 110,
                  height: 34,
                  child: TextField(
                    onChanged: (v) => setState(() => _search = v),
                    style: AppText.caption.copyWith(color: c.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Search coin…',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SegmentedTabs(
                    tabs: _tabs,
                    selected: _tab,
                    onSelected: (tab) {
                      setState(() => _tab = tab);
                      _load();
                    },
                  ),
                ),
                const SizedBox(height: 8),
                if (_error != null)
                  DataStateView(
                    state: _error is NetworkFailure
                        ? DataStateKind.disconnected
                        : DataStateKind.failed,
                    message: _error!.message,
                    onRetry: _load,
                  )
                else if (_filteredAssets.isEmpty)
                  const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No matching assets',
                  )
                else ...[
                  const TableHeader(
                    cells: ['Name', 'Price', '24h', 'Volume'],
                    flex: [4, 3, 2, 3],
                  ),
                  for (final row in _filteredAssets) ...[
                    AssetRowTile(
                      asset: row,
                      ticker:
                          _tickers[row.symbol] ??
                          _tickers[BinanceMarketData.baseSymbolFromPair(
                            row.symbol,
                          )],
                      onTap: () => _selectSymbol(
                        BinanceMarketData.baseSymbolFromPair(row.symbol),
                      ),
                    ),
                    const RowDivider(),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
  T? get lastOrNull => isEmpty ? null : last;
}
