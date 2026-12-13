import 'dart:async';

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
import '../../../core/widgets/charts/sparkline.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _tabs = ['hot', 'gainers', 'losers', 'volume'];
  static const _heroPairs = ['BTC', 'ETH', 'SOL'];

  String _tab = 'hot';
  String _heroPair = 'BTC';
  MarketOverview? _overview;
  List<AssetRow> _baseAssets = [];
  Map<String, BinanceLiveTicker> _restTickers = {};
  Map<String, BinanceLiveTicker> _wsTickers = {};
  List<NewsOut> _news = [];
  List<Decimal> _heroCloses = [];
  bool _loading = true;
  Failure? _error;
  StreamSubscription<Map<String, BinanceLiveTicker>>? _tickerSub;
  String _tickerKey = '';
  Timer? _uiTimer;
  Timer? _restPoll;
  List<String> _symbols = const [];
  bool _pollingTickers = false;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
    _loadHero();
  }

  @override
  void dispose() {
    _tickerSub?.cancel();
    _uiTimer?.cancel();
    _restPoll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final gateway = _gateway;
    final overviewF = gateway.getMarketOverview(limit: 10);
    final assetsF = gateway.getMarketAssets(tab: 'hot', limit: 20);
    final newsF = gateway.getMarketNews(limit: 4);
    final overview = await overviewF;
    final assets = await assetsF;
    final news = await newsF;

    var failure = overview.errorOrNull;
    failure ??= assets.errorOrNull;

    final rows = assets.valueOrNull ?? overview.valueOrNull?.assets ?? [];
    final symbols = rows
        .map((r) => BinanceMarketData.baseSymbolFromPair(r.symbol))
        .toSet()
        .toList();
    final rest = await gateway.fetchBinanceTickers24h(symbols);

    if (!mounted) return;
    setState(() {
      _overview = overview.valueOrNull;
      _baseAssets = rows;
      _news = news.valueOrNull?.items ?? [];
      _restTickers = rest;
      _loading = false;
      _error = failure;
    });
    _symbols = symbols;
    _startRestPoll();
    _syncTickerStream(symbols);
  }

  /// Coalesces rapid ticker batches into at most one rebuild per window.
  /// The raw stream can push several batches per second; rebuilding the whole
  /// screen that often is what made prices look stuck on slow devices.
  void _scheduleUiUpdate() {
    _uiTimer ??= Timer(const Duration(milliseconds: 750), () {
      _uiTimer = null;
      if (mounted) setState(() {});
    });
  }

  /// REST fallback: keeps values fresh even if the WebSocket stalls silently.
  void _startRestPoll() {
    _restPoll?.cancel();
    _restPoll = Timer.periodic(const Duration(seconds: 10), (_) async {
      if (!mounted || _symbols.isEmpty || _pollingTickers) return;
      _pollingTickers = true;
      final tickers = await _gateway.fetchBinanceTickers24h(_symbols);
      _pollingTickers = false;
      if (!mounted || tickers.isEmpty) return;
      _restTickers = {..._restTickers, ...tickers};
      _scheduleUiUpdate();
    });
  }

  Future<void> _loadHero() async {
    try {
      final candles = await _gateway.fetchBinanceKlines(
        _heroPair,
        '15m',
        limit: 32,
      );
      if (!mounted) return;
      setState(() => _heroCloses = candles.map((c) => c.c).toList());
    } catch (_) {
      if (!mounted) return;
      setState(() => _heroCloses = const []);
    }
  }

  void _syncTickerStream(List<String> symbols) {
    final unique = symbols.toSet().toList()..sort();
    final key = unique.join(',');
    if (key == _tickerKey || unique.isEmpty) return;
    _tickerKey = key;
    _tickerSub?.cancel();
    _tickerSub = _gateway.binanceTickerStream(unique).listen((tickers) {
      if (!mounted) return;
      _wsTickers = {..._wsTickers, ...tickers};
      _scheduleUiUpdate();
    });
  }

  /// Freshest source per symbol: WS normally wins, REST fills gaps/stalls.
  BinanceLiveTicker? _liveTicker(String symbol) {
    final ws = _wsTickers[symbol];
    final rest = _restTickers[symbol];
    if (ws == null) return rest;
    if (rest == null) return ws;
    return rest.updatedAt.isAfter(ws.updatedAt) ? rest : ws;
  }

  List<AssetRow> get _mergedAssets {
    final rows = _baseAssets.isEmpty ? _fallbackRows() : _baseAssets;
    final merged = rows.map((row) {
      final sym = BinanceMarketData.baseSymbolFromPair(row.symbol);
      final live = _liveTicker(sym);
      if (live == null) return row.copyWith(symbol: sym);
      return row.copyWith(
        symbol: sym,
        price: live.price,
        change24hPct: live.change24hPct,
        high24h: live.high24h,
        low24h: live.low24h,
        volume24h: live.volume24h,
        priceUpdatedAt: live.updatedAt,
      );
    }).toList();
    merged.sort((a, b) {
      final ra = BinanceMarketData.canonicalSymbolRank[a.symbol] ?? 999;
      final rb = BinanceMarketData.canonicalSymbolRank[b.symbol] ?? 999;
      if (ra != rb) return ra.compareTo(rb);
      return (b.marketCap ?? Decimal.zero).compareTo(
        a.marketCap ?? Decimal.zero,
      );
    });
    return merged;
  }

  List<AssetRow> get _tableAssets {
    final copy = [..._mergedAssets];
    switch (_tab) {
      case 'gainers':
        copy.sort(
          (a, b) => (b.change24hPct ?? Decimal.zero).compareTo(
            a.change24hPct ?? Decimal.zero,
          ),
        );
      case 'losers':
        copy.sort(
          (a, b) => (a.change24hPct ?? Decimal.zero).compareTo(
            b.change24hPct ?? Decimal.zero,
          ),
        );
      case 'volume':
        copy.sort(
          (a, b) => (b.volume24h ?? Decimal.zero).compareTo(
            a.volume24h ?? Decimal.zero,
          ),
        );
    }
    return copy.take(12).toList();
  }

  static List<AssetRow> _fallbackRows() => [
    for (var i = 0; i < BinanceMarketData.defaultSymbols.length; i++)
      AssetRow(
        symbol: BinanceMarketData.defaultSymbols[i],
        name:
            BinanceMarketData.names[BinanceMarketData.defaultSymbols[i]] ??
            BinanceMarketData.defaultSymbols[i],
        rank: i + 1,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pulse = _overview?.pulse;
    final heroAsset = _mergedAssets
        .where((a) => a.symbol == _heroPair)
        .firstOrNull;
    final heroTicker = _liveTicker(_heroPair);
    final heroPrice = heroTicker?.price ?? heroAsset?.price;
    final heroChange =
        heroTicker?.change24hPct ?? heroAsset?.change24hPct ?? Decimal.zero;
    final heroHigh = heroTicker?.high24h ?? heroAsset?.high24h;
    final heroLow = heroTicker?.low24h ?? heroAsset?.low24h;
    final heroVol = heroTicker?.volume24h ?? heroAsset?.volume24h;
    final sparkValues = _heroCloses.isEmpty
        ? <Decimal>[]
        : [
            ..._heroCloses.take(_heroCloses.length - 1),
            if (heroPrice != null && heroPrice > Decimal.zero) heroPrice,
          ];
    final rangePct =
        heroPrice != null &&
            heroLow != null &&
            heroHigh != null &&
            heroHigh > heroLow
        ? ((heroPrice - heroLow) * Decimal.fromInt(100) / (heroHigh - heroLow))
              .toDecimal(scaleOnInfinitePrecision: 8)
              .clamp(Decimal.zero, Decimal.fromInt(100))
        : Decimal.fromInt(50);

    final user = ref.watch(authControllerProvider).user;
    final showKycBanner = user != null && !user.isKycApproved;
    final isKycPending = user?.kycStatus == 'pending';
    final isKycRejected = user?.kycStatus == 'rejected';
    return AppScaffold(
      titleWidget: BrandText(style: AppText.screenTitle),
      actions: const QuantaChainLogo(size: 26, showWordmark: false),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showKycBanner) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isKycRejected
                    ? c.negative.withValues(alpha: 0.12)
                    : isKycPending
                    ? c.warningSoft
                    : c.accentSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isKycRejected
                      ? c.negative.withValues(alpha: 0.45)
                      : isKycPending
                      ? c.warning.withValues(alpha: 0.45)
                      : c.primary.withValues(alpha: 0.45),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        isKycPending
                            ? Icons.hourglass_top_outlined
                            : Icons.verified_user_outlined,
                        size: 18,
                        color: isKycRejected
                            ? c.negative
                            : isKycPending
                            ? c.warning
                            : c.accentText,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isKycRejected
                              ? 'KYC Rejected — Action Required'
                              : isKycPending
                              ? 'KYC Verification Pending'
                              : 'Identity Verification (KYC) Required',
                          style: AppText.body.copyWith(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isKycRejected
                        ? 'Your KYC submission was rejected. Please review and resubmit your verification details.'
                        : isKycPending
                        ? 'Your KYC submission is under administrator review.'
                        : 'Complete your Identity Verification (KYC) to unlock live trading and on-chain withdrawals.',
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PrimaryButton(
                      label: isKycPending ? 'View KYC Status' : 'Complete KYC',
                      compact: true,
                      onPressed: () =>
                          context.push('${AppRoutes.settings}?tab=security'),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Kicker('Real-Time Crypto Intelligence'),
          const SizedBox(height: 10),
          Text(
            'Track, Analyze & Simulate',
            style: AppText.heroDisplay.copyWith(color: c.textPrimary),
          ),
          Text(
            'Crypto Markets',
            style: AppText.heroDisplay.copyWith(color: c.accentText),
          ),
          const SizedBox(height: 10),
          Text(
            'Live Binance spot streams, multi-source data aggregation, '
            'Ethereum whale flow tracking, 24-hour volatility forecasting, '
            'and simulated spot execution in one workspace.',
            style: AppText.body.copyWith(color: c.textSecondary, height: 1.7),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Get Started',
                  onPressed: () => context.push(AppRoutes.register),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  label: 'Explore Markets',
                  onPressed: () => context.go(AppRoutes.markets),
                ),
              ),
            ],
          ),
          if (pulse != null) ...[
            const SizedBox(height: 16),
            Divider(color: c.border),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _HeroStat(
                    label: 'Global Market Cap',
                    value: formatUsdCompact(pulse.totalMarketCapUsd),
                  ),
                ),
                Expanded(
                  child: _HeroStat(
                    label: '24h Spot Volume',
                    value: formatUsdCompact(pulse.totalVolume24hUsd),
                  ),
                ),
                Expanded(
                  child: _HeroStat(
                    label: 'BTC Dominance',
                    value: pulse.btcDominancePct == null
                        ? '-'
                        : '${pulse.btcDominancePct!.toStringAsFixed(1)}%',
                    valueColor: c.accentText,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 22),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedTabs(
                      tabs: _heroPairs,
                      selected: _heroPair,
                      onSelected: (pair) {
                        setState(() {
                          _heroPair = pair;
                          _heroCloses = const [];
                        });
                        _loadHero();
                      },
                    ),
                    StatusPill(
                      status: _wsTickers.isNotEmpty
                          ? StatusKind.live
                          : StatusKind.connecting,
                      label: _wsTickers.isNotEmpty
                          ? 'Binance WS'
                          : 'Connecting',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Kicker(
                            '${BinanceMarketData.names[_heroPair] ?? _heroPair} Spot',
                          ),
                          const SizedBox(height: 4),
                          Text(
                            formatCurrency(heroPrice),
                            style: AppText.heroNumber.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppBadge(
                      formatPercent(heroChange),
                      tone: heroChange >= Decimal.zero
                          ? AppBadgeTone.success
                          : AppBadgeTone.danger,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Sparkline(values: sparkValues),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '24h Low: ${formatCurrency(heroLow)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.mono.copyWith(
                          color: c.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '24h High: ${formatCurrency(heroHigh)}',
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.mono.copyWith(
                          color: c.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: rangePct.toDouble() / 100,
                    minHeight: 5,
                    backgroundColor: c.rail,
                    color: c.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '24h Vol: ${formatUsdCompact(heroVol)}',
                      style: AppText.mono.copyWith(
                        color: c.textMuted,
                        fontSize: 10,
                      ),
                    ),
                    LinkButton(
                      label: 'Open Chart →',
                      onPressed: () => context.go(AppRoutes.markets),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Kicker('Live Binance Feed'),
              const SizedBox(height: 2),
              Text(
                "Today's Crypto Prices",
                style: AppText.heroDisplay.copyWith(
                  fontSize: 20,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedTabs(
                  tabs: _tabs,
                  selected: _tab,
                  onSelected: (tab) => setState(() => _tab = tab),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppCard(
            padding: 8,
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(8),
                    child: DataStateView(
                      state: DataStateKind.loading,
                      title: 'Loading markets…',
                    ),
                  )
                : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: DataStateView(
                      state: _error is NetworkFailure
                          ? DataStateKind.disconnected
                          : DataStateKind.failed,
                      message: _error!.message,
                      onRetry: _load,
                    ),
                  )
                : Column(
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: TableHeader(
                          cells: ['Name', 'Price', '24h', 'Action'],
                          flex: [4, 3, 2, 2],
                        ),
                      ),
                      for (final asset in _tableAssets) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: AssetRowTile(
                            asset: asset,
                            ticker: _liveTicker(asset.symbol),
                            onTap: () => context.go(AppRoutes.markets),
                            onTrade: () => context.go(AppRoutes.trade),
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 22),
          const _PlatformCards(),
          if (_news.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Kicker('Aggregated Headlines'),
                      const SizedBox(height: 2),
                      Text(
                        'Latest Market News',
                        style: AppText.heroDisplay.copyWith(
                          fontSize: 20,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                LinkButton(
                  label: 'All News →',
                  onPressed: () => context.push(AppRoutes.sentiment),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final item in _news) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cleanSourceName(item.sourceName).toUpperCase(),
                      style: AppText.kicker.copyWith(color: c.accentText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatUtcDate(item.publishedAt),
                      style: AppText.mono.copyWith(
                        color: c.textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          const DisclaimerFooter(),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: AppText.kicker.copyWith(color: c.textMuted, fontSize: 8),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: AppText.mono.copyWith(
            color: valueColor ?? c.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _PlatformCards extends StatelessWidget {
  const _PlatformCards();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget card({
      required String kicker,
      required String tag,
      required String title,
      required String body,
      required String link,
      required VoidCallback onTap,
    }) => AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Kicker(kicker)),
              AppBadge(tag, tone: AppBadgeTone.success),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: AppText.cardTitle.copyWith(
              color: c.textPrimary,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: AppText.caption.copyWith(color: c.textMuted, height: 1.5),
          ),
          const SizedBox(height: 10),
          Divider(color: c.border, height: 1),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: LinkButton(label: '$link →', onPressed: onTap),
          ),
        ],
      ),
    );

    return Column(
      children: [
        card(
          kicker: 'Market Intelligence',
          tag: 'multi-source',
          title: 'Market & On-Chain Feeds',
          body:
              'Browser-direct Binance WebSocket streams paired with '
              'CoinGecko metrics, RSS/NewsAPI aggregation, and Ethereum '
              'whale flow tracking.',
          link: 'Open Markets',
          onTap: () => context.go(AppRoutes.markets),
        ),
        card(
          kicker: 'Paper Trading',
          tag: 'real-time',
          title: 'Spot Trading Terminal',
          body:
              'Real-time candlesticks with EMA/SMA/Bollinger overlays, live '
              'order book depth, and simulated spot execution.',
          link: 'Open Trading',
          onTap: () => context.go(AppRoutes.trade),
        ),
        card(
          kicker: 'Security & Account',
          tag: 'mfa + rbac',
          title: 'Auth & API Controls',
          body:
              'JWT + TOTP multi-factor authentication, session revocation, '
              'scoped API keys, and role-based system monitoring.',
          link: 'Account & Security',
          onTap: () => context.push(AppRoutes.settings),
        ),
      ],
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
