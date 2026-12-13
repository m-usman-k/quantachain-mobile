// Robustness of the JSON → DTO layer: real backends send numbers as strings,
// omit optional fields and occasionally send junk. Parsing must never throw.
import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  group('AssetRow.fromJson', () {
    test('parses a complete row', () {
      final row = AssetRow.fromJson({
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'image_url': 'https://x/btc.png',
        'rank': 1,
        'price': 47564.02,
        'change_1h_pct': 0.12,
        'change_24h_pct': -1.5,
        'change_7d_pct': 3.07,
        'market_cap': 940000000000.0,
        'volume_24h': 254674700.46,
        'high_24h': 48000.0,
        'low_24h': 46000.0,
        'price_updated_at': '2026-12-12T05:30:30Z',
        'sentiment': {'index': 50.0, 'label': 'neutral', 'score': 0.0},
      });
      expect(row.symbol, 'BTC');
      expect(row.name, 'Bitcoin');
      expect(row.rank, 1);
      expect(row.price, Decimal.parse('47564.02'));
      expect(row.change24hPct, Decimal.parse('-1.5'));
      expect(row.priceUpdatedAt, DateTime.utc(2026, 12, 12, 5, 30, 30));
      expect(row.sentiment.label, 'neutral');
    });

    test('accepts numeric strings', () {
      final row = AssetRow.fromJson({
        'symbol': 'ETH',
        'price': '1464.85',
        'rank': '2',
        'change_24h_pct': '1.44',
      });
      expect(row.price, Decimal.parse('1464.85'));
      expect(row.rank, 2);
      expect(row.change24hPct, Decimal.parse('1.44'));
    });

    test('empty JSON falls back to empty strings and nulls', () {
      final row = AssetRow.fromJson({});
      expect(row.symbol, '');
      expect(row.name, '');
      expect(row.price, isNull);
      expect(row.rank, isNull);
      expect(row.sentiment.label, isNull);
    });

    test('name falls back to symbol', () {
      final row = AssetRow.fromJson({'symbol': 'SOL'});
      expect(row.name, 'SOL');
    });

    test('an unparseable date becomes null instead of throwing', () {
      final row = AssetRow.fromJson({
        'symbol': 'BTC',
        'price_updated_at': 'not-a-date',
      });
      expect(row.priceUpdatedAt, isNull);
    });

    test('scientific-notation doubles are converted losslessly', () {
      final row = AssetRow.fromJson({'symbol': 'X', 'price': 1.5e-7});
      expect(row.price, Decimal.parse('0.00000015'));
    });

    test('copyWith keeps unnamed fields and overrides named ones', () {
      final row = AssetRow.fromJson({
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'rank': 1,
        'price': 100,
      });
      final copy = row.copyWith(symbol: 'WBTC', price: Decimal.fromInt(200));
      expect(copy.symbol, 'WBTC');
      expect(copy.name, 'Bitcoin');
      expect(copy.rank, 1);
      expect(copy.price, Decimal.fromInt(200));
    });
  });

  group('SentimentBadge.fromJson', () {
    test('defaults to empty', () {
      const empty = SentimentBadge.empty;
      expect(SentimentBadge.fromJson({}).index, empty.index);
      expect(SentimentBadge.fromJson({}).label, empty.label);
    });

    test('parses index, label, score and date', () {
      final badge = SentimentBadge.fromJson({
        'index': '62',
        'label': 'greed',
        'score': 0.4,
        'as_of': '2026-12-12T05:00:00Z',
      });
      expect(badge.index, Decimal.fromInt(62));
      expect(badge.label, 'greed');
      expect(badge.score, Decimal.parse('0.4'));
      expect(badge.asOf, DateTime.utc(2026, 12, 12, 5));
    });
  });

  group('MarketPulse.fromJson', () {
    test('parses mixed numeric types', () {
      final pulse = MarketPulse.fromJson({
        'fear_greed_value': 62,
        'fear_greed_label': 'Greed',
        'total_market_cap_usd': '2350000000000',
        'btc_dominance_pct': 54.2,
        'active_cryptocurrencies': '25000',
        'updated_at': '2026-12-12T05:00:00Z',
      });
      expect(pulse.fearGreedValue, Decimal.fromInt(62));
      expect(pulse.totalMarketCapUsd, Decimal.parse('2350000000000'));
      expect(pulse.btcDominancePct, Decimal.parse('54.2'));
      expect(pulse.activeCryptocurrencies, 25000);
      expect(pulse.updatedAt, DateTime.utc(2026, 12, 12, 5));
    });

    test('missing fields are null', () {
      final pulse = MarketPulse.fromJson({});
      expect(pulse.fearGreedValue, isNull);
      expect(pulse.totalVolume24hUsd, isNull);
      expect(pulse.updatedAt, isNull);
    });
  });

  group('MarketOverview.fromJson', () {
    test('parses pulse, assets, sentiment and flags', () {
      final overview = MarketOverview.fromJson({
        'pulse': {'fear_greed_value': 10},
        'assets': [
          {'symbol': 'BTC', 'price': 1},
          {'symbol': 'ETH', 'price': 2},
        ],
        'global_sentiment': {'label': 'fear'},
        'ingestion_active': true,
        'generated_at': '2026-12-12T05:00:00Z',
      });
      expect(overview.pulse.fearGreedValue, Decimal.fromInt(10));
      expect(overview.assets, hasLength(2));
      expect(overview.assets.last.symbol, 'ETH');
      expect(overview.globalSentiment.label, 'fear');
      expect(overview.ingestionActive, isTrue);
      expect(overview.generatedAt, DateTime.utc(2026, 12, 12, 5));
    });

    test('empty JSON still yields a valid object', () {
      final overview = MarketOverview.fromJson({});
      expect(overview.pulse.fearGreedValue, isNull);
      expect(overview.assets, isEmpty);
      expect(overview.ingestionActive, isFalse);
      expect(overview.generatedAt, isA<DateTime>());
    });

    test('non-list assets and non-map entries are tolerated', () {
      final overview = MarketOverview.fromJson({
        'assets': 'nope',
      });
      expect(overview.assets, isEmpty);
      final mixed = MarketOverview.fromJson({
        'assets': [
          {'symbol': 'BTC'},
          'junk',
          42,
        ],
      });
      expect(mixed.assets, hasLength(1));
    });
  });

  group('CandleOut.fromJson', () {
    test('parses OHLCV sent as strings', () {
      final candle = CandleOut.fromJson({
        't': '2026-12-12T05:00:00Z',
        'o': '47000.0',
        'h': '47600.5',
        'l': '46900.0',
        'c': '47564.02',
        'v': '12.5',
        'qv': '590000',
        'n': '42',
        'closed': 'true',
      });
      expect(candle.t, DateTime.utc(2026, 12, 12, 5));
      expect(candle.h, Decimal.parse('47600.5'));
      expect(candle.n, 42);
      expect(candle.closed, isTrue);
    });

    test('qv defaults to zero and closed to false', () {
      final candle = CandleOut.fromJson({'t': '2026-12-12T05:00:00Z'});
      expect(candle.qv, Decimal.zero);
      expect(candle.closed, isFalse);
      expect(candle.o, Decimal.zero);
    });
  });

  group('CandleSeries.fromJson', () {
    test('parses candles and count', () {
      final series = CandleSeries.fromJson({
        'symbol': 'BTC',
        'interval': '1h',
        'count': '2',
        'candles': [
          {'c': 1},
          {'c': 2},
        ],
      });
      expect(series.symbol, 'BTC');
      expect(series.count, 2);
      expect(series.candles, hasLength(2));
      expect(series.candles.last.c, Decimal.fromInt(2));
    });

    test('missing fields fall back safely', () {
      final series = CandleSeries.fromJson({});
      expect(series.symbol, '');
      expect(series.count, 0);
      expect(series.candles, isEmpty);
    });
  });

  group('IndicatorValues / TechnicalIndicatorsOut', () {
    test('indicator values parse optional fields', () {
      final values = IndicatorValues.fromJson({
        'close': '100.5',
        'sma_20': 99.5,
        'rsi_14': '55.2',
      });
      expect(values.close, Decimal.parse('100.5'));
      expect(values.sma20, Decimal.parse('99.5'));
      expect(values.rsi14, Decimal.parse('55.2'));
      expect(values.sma200, isNull);
    });

    test('missing close falls back to zero', () {
      expect(IndicatorValues.fromJson({}).close, Decimal.zero);
    });

    test('technical indicators defaults', () {
      final out = TechnicalIndicatorsOut.fromJson({});
      expect(out.symbol, '');
      expect(out.candleCount, 0);
      expect(out.signalSummary, 'neutral');
      expect(out.reasons, isEmpty);
      expect(out.asOf, isA<DateTime>());
    });

    test('reasons drop empty strings', () {
      final out = TechnicalIndicatorsOut.fromJson({
        'reasons': ['RSI overbought', '', null],
      });
      expect(out.reasons, ['RSI overbought']);
    });
  });

  group('MarketDepthOut', () {
    test('fromLevels with both sides computes mid, spread and spreadPct', () {
      final depth = MarketDepthOut.fromLevels(
        symbol: 'btc',
        bids: [
          ['100', '1.5'],
          ['99', '2'],
        ],
        asks: [
          ['102', '1'],
        ],
        source: 'Binance WS',
      );
      expect(depth.symbol, 'BTC');
      expect(depth.pair, 'BTCUSDT');
      expect(depth.bestBid, Decimal.fromInt(100));
      expect(depth.bestAsk, Decimal.fromInt(102));
      expect(depth.mid, Decimal.fromInt(101));
      expect(depth.spread, Decimal.fromInt(2));
      expect(depth.spreadPct, Decimal.parse('1.98019801'));
      expect(depth.source, 'Binance WS');
    });

    test('fromLevels with one side only uses it as mid', () {
      final depth = MarketDepthOut.fromLevels(
        symbol: 'ETH',
        bids: [
          ['10', '1'],
        ],
        asks: const [],
        source: 'Binance WS',
      );
      expect(depth.mid, Decimal.fromInt(10));
      expect(depth.spread, isNull);
      expect(depth.spreadPct, isNull);
    });

    test('fromLevels with no rows has no best prices', () {
      final depth = MarketDepthOut.fromLevels(
        symbol: 'SOL',
        bids: const [],
        asks: const [],
        source: 'Binance WS',
      );
      expect(depth.bestBid, isNull);
      expect(depth.bestAsk, isNull);
      expect(depth.mid, isNull);
    });

    test('ragged rows never throw', () {
      final depth = MarketDepthOut.fromLevels(
        symbol: 'XRP',
        bids: [
          [],
          ['1'],
        ],
        asks: [
          ['2', '3', 'extra'],
        ],
        source: 'Binance WS',
      );
      expect(depth.bids.first.price, Decimal.zero);
      expect(depth.bids.last.amount, Decimal.zero);
      expect(depth.asks.first.price, Decimal.fromInt(2));
    });

    test('fromJson defaults the source to Backend', () {
      final depth = MarketDepthOut.fromJson({});
      expect(depth.source, 'Backend');
      expect(depth.bids, isEmpty);
      expect(depth.updatedAt, isA<DateTime>());
    });
  });

  group('NewsOut / SocialOut / NewsAnalysis', () {
    test('news defaults', () {
      final news = NewsOut.fromJson({});
      expect(news.id, '');
      expect(news.sourceName, 'News');
      expect(news.publishedAt, isA<DateTime>());
      expect(news.symbols, isEmpty);
      expect(news.analysis.status, 'pending');
    });

    test('news parses symbols and analysis sectors', () {
      final news = NewsOut.fromJson({
        'id': 'n1',
        'title': 'BTC rallies',
        'url': 'https://x',
        'published_at': '2026-12-12T05:00:00Z',
        'symbols': ['BTC', ''],
        'analysis': {
          'status': 'done',
          'impact_sectors': {'defi': 0.5, 'l1': '0.25'},
          'is_geopolitical': 1,
        },
      });
      expect(news.symbols, ['BTC']);
      expect(news.analysis.impactSectors['defi'], Decimal.parse('0.5'));
      expect(news.analysis.impactSectors['l1'], Decimal.parse('0.25'));
      expect(news.analysis.isGeopolitical, isTrue);
    });

    test('social defaults counters', () {
      final social = SocialOut.fromJson({});
      expect(social.score, 0);
      expect(social.comments, 0);
      expect(social.symbols, isEmpty);
    });
  });
}
