import 'dart:async';
import 'dart:math';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/errors/failure.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/charts/app_line_chart.dart';
import '../../../core/widgets/charts/candle_chart.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';

class TradeScreen extends ConsumerStatefulWidget {
  const TradeScreen({super.key});

  @override
  ConsumerState<TradeScreen> createState() => _TradeScreenState();
}

class _TradeScreenState extends ConsumerState<TradeScreen> {
  static const _intervals = ['1m', '5m', '15m', '1h', '4h', '1d'];
  static const _pairs = ['BTC', 'ETH', 'SOL', 'BNB', 'XRP'];

  final _quantity = TextEditingController(text: '0.01');
  final _limitPrice = TextEditingController();
  final _stopPrice = TextEditingController();

  TradingCapabilities? _capabilities;
  PortfolioOut? _portfolio;
  List<PortfolioHistoryPoint> _history = [];
  List<OrderOut> _orders = [];
  List<FillOut> _fills = [];
  List<CandleOut> _candles = [];
  CandleOut? _liveCandle;
  MarketDepthOut? _depth;
  List<BinanceTrade> _trades = [];
  Map<String, BinanceLiveTicker> _tickers = {};

  String _symbol = 'BTC';
  String _interval = '1h';
  String _mode = 'paper';
  String _side = 'buy';
  String _orderType = 'market';
  String _bookTab = 'book';
  String _bottomTab = 'positions';

  bool _loading = true;
  Failure? _error;
  String? _feedback;
  bool _submitting = false;
  String? _pendingClientOrderId;
  String? _unknownClientOrderId;
  String? _validationError;
  DateTime _now = DateTime.now().toUtc();

  StreamSubscription<CandleOut>? _klineSub;
  StreamSubscription<MarketDepthOut>? _depthSub;
  StreamSubscription<List<BinanceTrade>>? _tradeSub;
  StreamSubscription<Map<String, BinanceLiveTicker>>? _tickerSub;
  Timer? _clock;
  Timer? _refresh;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now().toUtc());
    });
    _load();
    _loadMarket();
    _subscribe();
    _refresh = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _clock?.cancel();
    _refresh?.cancel();
    _klineSub?.cancel();
    _depthSub?.cancel();
    _tradeSub?.cancel();
    _tickerSub?.cancel();
    _quantity.dispose();
    _limitPrice.dispose();
    _stopPrice.dispose();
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
    final mode = await gateway.getTradingMode();
    final portfolio = await gateway.getPortfolio(mode: _mode);
    final history = await gateway.getPortfolioHistory(mode: _mode);
    final orders = await gateway.getOrders(limit: 20, mode: _mode);
    final fills = await gateway.getFills(limit: 20, mode: _mode);
    if (!mounted) return;
    setState(() {
      _capabilities = mode.valueOrNull ?? _capabilities;
      _portfolio = portfolio.valueOrNull ?? _portfolio;
      _history = history.valueOrNull ?? _history;
      _orders = orders.valueOrNull?.items ?? _orders;
      _fills = fills.valueOrNull?.items ?? _fills;
      if (!silent) {
        _loading = false;
        _error = portfolio.errorOrNull;
      }
    });
  }

  Future<void> _loadMarket() async {
    final gateway = _gateway;
    final candles = await gateway
        .fetchBinanceKlines(_symbol, _interval, limit: 150)
        .then((rows) async {
          if (rows.isNotEmpty) return rows;
          return (await gateway.getMarketCandles(
                _symbol,
                interval: _interval,
                limit: 120,
              )).valueOrNull ??
              const <CandleOut>[];
        })
        .catchError((Object _) async {
          final fallback = await gateway.getMarketCandles(
            _symbol,
            interval: _interval,
            limit: 120,
          );
          return fallback.valueOrNull ?? const <CandleOut>[];
        });
    MarketDepthOut? depth;
    try {
      depth = await gateway.fetchBinanceDepth(_symbol, limit: 20);
    } catch (_) {
      depth = (await gateway.getMarketDepth(_symbol)).valueOrNull;
    }
    if (!mounted) return;
    setState(() {
      _candles = candles;
      _depth = depth;
    });
  }

  void _subscribe() {
    final gateway = _gateway;
    _klineSub?.cancel();
    _depthSub?.cancel();
    _tradeSub?.cancel();
    _tickerSub?.cancel();
    _klineSub = gateway.binanceKlineStream(_symbol, _interval).listen((c) {
      if (mounted) setState(() => _liveCandle = c);
    });
    _depthSub = gateway.binanceDepthStream(_symbol).listen((d) {
      if (mounted) setState(() => _depth = d);
    });
    _tradeSub = gateway.binanceTradeStream(_symbol).listen((t) {
      if (mounted) setState(() => _trades = t);
    });
    _tickerSub = gateway.binanceTickerStream([..._pairs, _symbol]).listen((
      tickers,
    ) {
      if (mounted) setState(() => _tickers = {..._tickers, ...tickers});
    });
  }

  Future<void> _selectSymbol(String symbol) async {
    setState(() {
      _symbol = symbol;
      _liveCandle = null;
      _trades = [];
    });
    await _loadMarket();
    _subscribe();
  }

  Future<void> _selectInterval(String interval) async {
    setState(() {
      _interval = interval;
      _liveCandle = null;
    });
    await _loadMarket();
    _subscribe();
  }

  PortfolioOut? get _livePortfolio {
    final portfolio = _portfolio;
    if (portfolio == null) return null;
    var totalUnrealized = Decimal.zero;
    var totalPositionValue = Decimal.zero;
    final positions = portfolio.positions.map((pos) {
      final livePrice =
          (pos.symbol == _symbol ? _liveCandle?.c : null) ??
          _tickers[pos.symbol]?.price ??
          pos.currentPrice;
      final marketValue = pos.quantity * (livePrice ?? Decimal.zero);
      final cost = pos.quantity * pos.avgEntryPrice;
      final unrealized = marketValue - cost;
      final pct = cost > Decimal.zero
          ? (unrealized * Decimal.fromInt(100) / cost).toDecimal(
              scaleOnInfinitePrecision: 8,
            )
          : Decimal.zero;
      totalPositionValue += marketValue;
      totalUnrealized += unrealized;
      return pos.copyWith(
        currentPrice: livePrice,
        marketValue: marketValue,
        unrealizedPnl: unrealized,
        unrealizedPnlPct: pct,
      );
    }).toList();
    return portfolio.copyWith(
      positions: positions,
      unrealizedPnl: totalUnrealized,
      equity: portfolio.cash + totalPositionValue,
    );
  }

  PortfolioPosition? get _activePosition {
    final positions = _livePortfolio?.positions ?? const <PortfolioPosition>[];
    for (final p in positions) {
      if (p.symbol == _symbol) return p;
    }
    return null;
  }

  Decimal? get _lastPrice {
    final ticker = _tickers[_symbol];
    return _liveCandle?.c ??
        ticker?.price ??
        _depth?.mid ??
        _candles.lastOrNull?.c ??
        _activePosition?.currentPrice;
  }

  DateTime? get _activeQuoteAt =>
      _liveCandle?.t ?? _tickers[_symbol]?.updatedAt ?? _portfolio?.updatedAt;

  bool get _quoteStale => isQuoteStale(_activeQuoteAt, now: _now);

  Decimal get _effectivePrice {
    if (_orderType == 'limit' && _limitPrice.text.isNotEmpty) {
      return Decimal.tryParse(_limitPrice.text) ?? Decimal.zero;
    }
    if (_orderType == 'stop_loss' && _stopPrice.text.isNotEmpty) {
      return Decimal.tryParse(_stopPrice.text) ?? Decimal.zero;
    }
    return _lastPrice ?? Decimal.zero;
  }

  void _percentPreset(double pct) {
    final portfolio = _livePortfolio;
    if (portfolio == null) return;
    final fraction = Decimal.parse(pct.toString());
    if (_side == 'sell' && _activePosition != null) {
      final qty = _activePosition!.quantity * fraction;
      _quantity.text = qty.toString();
    } else if (_side == 'buy') {
      final refPrice = _limitPrice.text.isNotEmpty
          ? Decimal.tryParse(_limitPrice.text)
          : _lastPrice;
      if (refPrice != null && refPrice > Decimal.zero) {
        final qty = (portfolio.cash * fraction / refPrice).toDecimal(
          scaleOnInfinitePrecision: 8,
        );
        _quantity.text = qty.toStringAsFixed(6);
      }
    }
    setState(() {});
  }

  void _openReview() {
    final check = validatePaperOrder(
      PaperOrderValidationInput(
        side: _side,
        type: _orderType,
        quantity: Decimal.tryParse(_quantity.text) ?? Decimal.zero,
        limitPrice: Decimal.tryParse(_limitPrice.text),
        stopPrice: Decimal.tryParse(_stopPrice.text),
        availableCash: _livePortfolio?.cash ?? Decimal.zero,
        availablePositionQty: _activePosition?.quantity ?? Decimal.zero,
        referencePrice: _lastPrice,
      ),
    );
    if (!check.valid) {
      setState(() => _validationError = check.error);
      return;
    }
    setState(() {
      _validationError = null;
      _pendingClientOrderId ??= _newClientOrderId();
    });
    _showReviewSheet();
  }

  static String _newClientOrderId() {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rnd = Random().nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return 'qc_${ts}_$rnd';
  }

  Future<void> _showReviewSheet() async {
    final c = context.colors;
    final user = ref.read(authControllerProvider).user;
    if (_mode == 'live' &&
        (_capabilities?.kycRequiredForLive ?? true) &&
        !(user?.isKycApproved ?? false)) {
      setState(() {
        _validationError =
            'Identity verification (KYC) must be approved before placing live orders.';
      });
      return;
    }
    final quantity = Decimal.tryParse(_quantity.text) ?? Decimal.zero;
    final price = _effectivePrice;
    final total = quantity * price;
    final feeRate = _capabilities?.paperFeeRate ?? Decimal.parse('0.001');
    final fee = total * feeRate;

    final confirmed = await showConfirmSheet(
      context,
      title: _mode == 'live' ? 'Confirm Live Order' : 'Confirm Paper Order',
      description: _mode == 'live'
          ? 'Live spot order funded by your QuantaChain USDT wallet.'
          : 'Virtual paper-trading order. No real funds or exchange orders are sent.',
      confirmLabel: 'Confirm Order',
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.rail,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Asset: $_symbol · Side: ${_side.toUpperCase()}',
              style: AppText.mono.copyWith(color: c.textPrimary, fontSize: 11),
            ),
            Text(
              'Type: ${_orderType.toUpperCase()} · Quantity: ${_quantity.text}',
              style: AppText.mono.copyWith(color: c.textPrimary, fontSize: 11),
            ),
            Text(
              'Est. Total: ${formatCurrency(total)} · Fee: ${formatCurrency(fee)}',
              style: AppText.mono.copyWith(color: c.textPrimary, fontSize: 11),
            ),
            Text(
              'Quote evaluated at: ${formatUtcDate(_activeQuoteAt)}',
              style: AppText.mono.copyWith(color: c.textMuted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) await _submitOrder();
  }

  Future<void> _submitOrder() async {
    final clientOrderId = _pendingClientOrderId ?? _newClientOrderId();
    final quantity = Decimal.tryParse(_quantity.text) ?? Decimal.zero;
    setState(() {
      _submitting = true;
      _feedback = null;
    });
    final result = await _gateway.placeOrder(
      OrderCreateInput(
        symbol: _symbol,
        side: _side,
        type: _orderType,
        quantity: quantity,
        price: _orderType == 'limit'
            ? Decimal.tryParse(_limitPrice.text)
            : null,
        stopPrice: _orderType == 'stop_loss'
            ? Decimal.tryParse(_stopPrice.text)
            : null,
        mode: _mode,
        clientOrderId: clientOrderId,
      ),
    );
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        setState(() {
          _feedback =
              'Paper order ${value.status}: '
              '${value.side.toUpperCase()} ${value.quantity} ${value.symbol}';
          _pendingClientOrderId = null;
          _unknownClientOrderId = null;
        });
        await _load(silent: true);
      case Err(:final error):
        if (error is UnknownExecutionFailure) {
          setState(() {
            _unknownClientOrderId = clientOrderId;
            _feedback = null;
          });
        } else if (error is ConflictFailure) {
          setState(() {
            _feedback = 'Duplicate order request reconciled.';
            _pendingClientOrderId = null;
          });
          await _load(silent: true);
        } else {
          setState(() => _feedback = error.message);
        }
    }
    if (mounted) setState(() => _submitting = false);
  }

  Future<void> _resolveUnknownOrder() async {
    final id = _unknownClientOrderId;
    if (id == null) return;
    final page = await _gateway.getOrders(limit: 50);
    final match = page.valueOrNull?.items
        .where((o) => o.clientOrderId == id)
        .toList();
    if (!mounted) return;
    if (match == null || match.isEmpty) {
      setState(() {
        _feedback =
            'Order $id not found yet. Do not submit again; check again shortly.';
      });
    } else {
      setState(() {
        _feedback = 'Order $id resolved: ${match.first.status}.';
        _unknownClientOrderId = null;
        _pendingClientOrderId = null;
      });
      await _load(silent: true);
    }
  }

  Future<void> _cancelOrder(String orderId) async {
    final result = await _gateway.cancelOrder(orderId);
    if (!mounted) return;
    setState(() {
      _feedback = switch (result) {
        Success() => 'Order cancelled.',
        Err(:final error) => error.message,
      };
    });
    await _load(silent: true);
  }

  Future<void> _resetAccount() async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Reset Paper Trading Account?',
      description:
          'This resets your virtual balance and clears open paper positions.',
      confirmLabel: 'Reset Balance',
      danger: true,
    );
    if (confirmed != true) return;
    final result = await _gateway.resetPaperAccount();
    if (!mounted) return;
    setState(() {
      _feedback = result.isSuccess
          ? 'Paper account reset to starting virtual balance.'
          : result.errorOrNull?.message;
    });
    await _load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = _livePortfolio;
    final latestCandle = _liveCandle ?? _candles.lastOrNull;
    final lastPrice = _lastPrice;
    final quantity = Decimal.tryParse(_quantity.text) ?? Decimal.zero;
    final estTotal = quantity * _effectivePrice;
    final feeRate = _capabilities?.paperFeeRate ?? Decimal.parse('0.001');
    final estFee = estTotal * feeRate;

    return AppScaffold(
      title: _mode == 'live' ? 'Live Spot Trading' : 'Spot Paper Trading',
      subtitle: _mode == 'live'
          ? 'Wallet-funded execution · live Binance market data'
          : 'Simulated execution · live Binance market data',
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_mode == 'paper') const SimulationBanner(),
          if (_capabilities?.liveEnabled == true) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                MiniPill(
                  label: 'Paper',
                  selected: _mode == 'paper',
                  onTap: () {
                    setState(() => _mode = 'paper');
                    _load();
                  },
                ),
                const SizedBox(width: 6),
                MiniPill(
                  label: 'Live',
                  selected: _mode == 'live',
                  onTap: () {
                    setState(() => _mode = 'live');
                    _load();
                  },
                ),
                const Spacer(),
                if (_mode == 'live')
                  SecondaryButton(
                    label: 'Wallets',
                    compact: true,
                    onPressed: () => context.push(AppRoutes.wallets),
                  ),
              ],
            ),
          ],
          if (_feedback != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.primary.withValues(alpha: 0.4)),
              ),
              child: Text(
                _feedback!,
                style: AppText.caption.copyWith(color: c.accentText),
              ),
            ),
          ],
          if (_unknownClientOrderId != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.warningSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.warning),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Execution status unknown',
                    style: AppText.body.copyWith(
                      color: c.warning,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Do not submit again. The order $_unknownClientOrderId '
                    'may still execute; resolve its status first.',
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Check status',
                    compact: true,
                    onPressed: _resolveUnknownOrder,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          AppCard(
            padding: 12,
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
                            for (final s in _pairs)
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
                    Text(
                      formatCurrency(lastPrice),
                      style: AppText.mono.copyWith(
                        color: c.accentText,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (live != null) ...[
                  const SizedBox(height: 8),
                  Divider(color: c.border, height: 1),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryStat(
                          label: 'Equity',
                          value: formatCurrency(live.equity),
                        ),
                      ),
                      Expanded(
                        child: _SummaryStat(
                          label: 'Cash',
                          value: formatCurrency(live.cash),
                        ),
                      ),
                      Expanded(
                        child: _SummaryStat(
                          label: 'Unrealised',
                          value: formatCurrency(live.unrealizedPnl),
                          color: live.unrealizedPnl >= Decimal.zero
                              ? c.accentText
                              : c.negative,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Reset Balance',
                    compact: true,
                    onPressed: _resetAccount,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: _bookTab == 'book' ? 'Order Book' : 'Live Trades',
            subtitle: _depth?.pair,
            action: SegmentedTabs(
              tabs: const ['book', 'trades'],
              selected: _bookTab,
              onSelected: (tab) => setState(() => _bookTab = tab),
            ),
            child: _bookTab == 'book'
                ? (_depth == null
                      ? const DataStateView(
                          state: DataStateKind.empty,
                          title: 'Order book unavailable',
                        )
                      : OrderBookView(
                          depth: _depth!,
                          levels: 8,
                          onPriceTap: (price) {
                            setState(() {
                              _orderType = 'limit';
                              _limitPrice.text = price.toString();
                            });
                          },
                        ))
                : TradeTapeView(trades: _trades),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: '$_symbol/USDT',
            action: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedTabs(
                tabs: _intervals,
                selected: _interval,
                onSelected: _selectInterval,
              ),
            ),
            child: _candles.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No candles loaded',
                  )
                : CandleChart(
                    candles: _candles,
                    liveCandle: _liveCandle,
                    interval: _interval,
                    height: 300,
                  ),
          ),
          const SizedBox(height: 12),
          AppCard(
            title: 'Spot Order',
            subtitle: _capabilities == null
                ? null
                : 'Fee ${(_capabilities!.paperFeeRate * Decimal.fromInt(100)).toStringAsFixed(2)}%',
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading account…',
                  )
                : _error != null
                ? DataStateView(
                    state: _error is NetworkFailure
                        ? DataStateKind.disconnected
                        : DataStateKind.failed,
                    title: _error is UnauthorizedFailure
                        ? 'Sign in to trade'
                        : 'Account unavailable',
                    message: _error!.message,
                    onRetry: _load,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_quoteStale) ...[
                        DataStateView(
                          state: DataStateKind.stale,
                          title:
                              'Quote older than ${BackendConfig.staleQuoteSeconds}s',
                          onRetry: () => _load(silent: true),
                        ),
                        const SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: _SideButton(
                              label: 'Buy',
                              selected: _side == 'buy',
                              color: c.primary,
                              selectedText: c.onPrimary,
                              onTap: () => setState(() => _side = 'buy'),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _SideButton(
                              label: 'Sell',
                              selected: _side == 'sell',
                              color: c.negative,
                              selectedText: c.onPrimary,
                              onTap: () => setState(() => _side = 'sell'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          for (final t in const [
                            ('market', 'Market'),
                            ('limit', 'Limit'),
                            ('stop_loss', 'Stop-Loss'),
                          ])
                            InkWell(
                              onTap: () => setState(() => _orderType = t.$1),
                              child: Container(
                                padding: const EdgeInsets.only(bottom: 4),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: _orderType == t.$1
                                          ? c.primary
                                          : AppExtraColors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  t.$2,
                                  style: AppText.captionSmall.copyWith(
                                    color: _orderType == t.$1
                                        ? c.accentText
                                        : c.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'Avbl',
                            style: AppText.captionSmall.copyWith(
                              color: c.textMuted,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _side == 'buy'
                                ? '${formatCurrency(live?.cash)} USDT'
                                : '${formatNumber(_activePosition?.quantity ?? Decimal.zero, decimals: 6)} $_symbol',
                            style: AppText.mono.copyWith(
                              color: c.textPrimary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_orderType == 'limit') ...[
                        AppTextField(
                          label: 'Price (USDT)',
                          controller: _limitPrice,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (_orderType == 'stop_loss') ...[
                        AppTextField(
                          label: 'Stop Price (USDT)',
                          controller: _stopPrice,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 8),
                      ],
                      AppTextField(
                        label: 'Amount ($_symbol)',
                        controller: _quantity,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (final pct in [0.25, 0.5, 0.75, 1.0])
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: pct == 1.0 ? 0 : 4,
                                ),
                                child: MiniPill(
                                  label: '${(pct * 100).round()}%',
                                  onTap: () => _percentPreset(pct),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Divider(color: c.border, height: 1),
                      const SizedBox(height: 8),
                      KeyValueRow(
                        label: 'Est. Total',
                        value: formatCurrency(estTotal),
                      ),
                      KeyValueRow(
                        label:
                            'Est. Fee (${(feeRate * Decimal.fromInt(100)).toStringAsFixed(2)}%)',
                        value: formatCurrency(estFee),
                      ),
                      if (_validationError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _validationError!,
                          style: AppText.captionSmall.copyWith(
                            color: c.negative,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      _side == 'buy'
                          ? PrimaryButton(
                              label: 'BUY $_symbol',
                              isLoading: _submitting,
                              onPressed: _openReview,
                            )
                          : _DangerButton(
                              label: 'SELL $_symbol',
                              isLoading: _submitting,
                              onPressed: _openReview,
                            ),
                    ],
                  ),
          ),
          const SizedBox(height: 12),
          if (live != null)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final (id, label) in [
                          ('positions', 'Positions (${live.positions.length})'),
                          ('orders', 'Orders (${_orders.length})'),
                          ('fills', 'Fills (${_fills.length})'),
                          ('equity', 'Equity Curve'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: MiniPill(
                              label: label,
                              selected: _bottomTab == id,
                              onTap: () => setState(() => _bottomTab = id),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_bottomTab == 'positions')
                    live.positions.isEmpty
                        ? const DataStateView(
                            state: DataStateKind.empty,
                            title: 'No open virtual positions',
                          )
                        : Column(
                            children: [
                              const TableHeader(
                                cells: ['Symbol', 'Qty', 'Avg', 'Mark', 'PnL'],
                              ),
                              for (final pos in live.positions) ...[
                                TableRowView(
                                  cells: [
                                    pos.symbol,
                                    pos.quantity.toStringAsFixed(4),
                                    formatCurrency(pos.avgEntryPrice),
                                    formatCurrency(pos.currentPrice),
                                    '${formatCurrency(pos.unrealizedPnl)} '
                                        '(${formatPercent(pos.unrealizedPnlPct)})',
                                  ],
                                  colors: [
                                    null,
                                    null,
                                    null,
                                    null,
                                    pos.unrealizedPnl >= Decimal.zero
                                        ? c.accentText
                                        : c.negative,
                                  ],
                                ),
                                const RowDivider(),
                              ],
                            ],
                          ),
                  if (_bottomTab == 'orders')
                    _orders.isEmpty
                        ? const DataStateView(
                            state: DataStateKind.empty,
                            title: 'No paper orders recorded yet',
                          )
                        : Column(
                            children: [
                              const TableHeader(
                                cells: ['Pair', 'Side/Type', 'Qty', 'Status'],
                              ),
                              for (final order in _orders) ...[
                                TableRowView(
                                  cells: [
                                    order.pair,
                                    '${order.side} · ${order.type}',
                                    order.quantity.toStringAsFixed(4),
                                    order.status,
                                  ],
                                  colors: [
                                    null,
                                    order.side == 'buy'
                                        ? c.accentText
                                        : c.negative,
                                    null,
                                    null,
                                  ],
                                ),
                                if (order.isOpen)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: LinkButton(
                                      label: 'Cancel',
                                      onPressed: () => _cancelOrder(order.id),
                                    ),
                                  ),
                                const RowDivider(),
                              ],
                            ],
                          ),
                  if (_bottomTab == 'fills')
                    _fills.isEmpty
                        ? const DataStateView(
                            state: DataStateKind.empty,
                            title: 'No fills recorded yet',
                          )
                        : Column(
                            children: [
                              const TableHeader(
                                cells: ['Symbol', 'Qty @ Price', 'Fee', 'PnL'],
                              ),
                              for (final fill in _fills) ...[
                                TableRowView(
                                  cells: [
                                    '${fill.side} ${fill.symbol}',
                                    '${fill.quantity.toStringAsFixed(4)} @ '
                                        '${formatCurrency(fill.price)}',
                                    formatCurrency(fill.fee),
                                    formatCurrency(fill.realizedPnl),
                                  ],
                                  colors: [
                                    fill.side == 'buy'
                                        ? c.accentText
                                        : c.negative,
                                    null,
                                    null,
                                    null,
                                  ],
                                ),
                                const RowDivider(),
                              ],
                            ],
                          ),
                  if (_bottomTab == 'equity')
                    _history.isEmpty
                        ? const DataStateView(
                            state: DataStateKind.empty,
                            title: 'No equity history yet',
                          )
                        : AppLineChart(
                            series: [
                              AppLineSeries(
                                name: 'Equity',
                                color: c.accentText,
                                axis: AppChartAxis.right,
                                points: _history
                                    .map((p) => AppChartPoint(p.ts, p.equity))
                                    .toList(),
                              ),
                            ],
                            height: 180,
                            rightLabelFormatter: (v) =>
                                '\$${formatNumber(v, decimals: 0)}',
                            semanticsLabel:
                                'Paper equity curve over ${_history.length} points',
                          ),
                ],
              ),
            ),
          if (latestCandle != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Last candle ${formatUtcDate(latestCandle.t)} · '
                'Auto-sync 5s',
                style: AppText.mono.copyWith(color: c.textMuted, fontSize: 9),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppText.captionSmall.copyWith(color: c.textMuted)),
        const SizedBox(height: 1),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.mono.copyWith(
            color: color ?? c.textPrimary,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.label,
    required this.selected,
    required this.color,
    required this.selectedText,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final Color selectedText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color : c.rail,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label.toUpperCase(),
          style: AppText.caption.copyWith(
            color: selected ? selectedText : c.textMuted,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DangerButton extends StatelessWidget {
  const _DangerButton({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: isLoading ? null : onPressed,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: c.negative,
          borderRadius: BorderRadius.circular(12),
        ),
        child: isLoading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: c.onPrimary,
                ),
              )
            : Text(label, style: AppText.button.copyWith(color: c.onPrimary)),
      ),
    );
  }
}

extension _LastOrNull<T> on List<T> {
  T? get lastOrNull => isEmpty ? null : last;
}
