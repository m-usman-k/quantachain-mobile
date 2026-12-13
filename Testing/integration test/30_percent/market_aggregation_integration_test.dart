import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

class _MarketAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path.replaceFirst('/api/v1', '');
    if (path == '/market/overview') {
      return _json(200, {
        'total_market_cap': 2500000000000,
        'btc_dominance': 56.2,
        'fear_greed_index': 68,
        'fear_greed_label': 'Greed',
        'assets': [
          {
            'symbol': 'BTC',
            'name': 'Bitcoin',
            'price': '95000',
            'change_24h_pct': '2.1',
          },
        ],
        'updated_at': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/market/assets') {
      return _json(200, [
        {'symbol': 'BTC', 'name': 'Bitcoin', 'price': '95000'},
        {'symbol': 'ETH', 'name': 'Ethereum', 'price': '3400'},
      ]);
    }
    if (path == '/market/assets/BTC/candles') {
      return _json(200, {
        'symbol': 'BTC',
        'interval': '1h',
        'candles': [
          {
            't': '2026-12-13T09:00:00Z',
            'o': 94500,
            'h': 95200,
            'l': 94400,
            'c': 95000,
            'v': 150,
          },
        ],
      });
    }
    if (path == '/market/assets/BTC/indicators') {
      return _json(200, {
        'symbol': 'BTC',
        'interval': '1h',
        'candle_count': 50,
        'signal_summary': 'buy',
        'indicators': {'rsi': 58.2},
        'reasons': ['EMA bullish'],
        'as_of': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/market/news') {
      return _json(200, {
        'items': [
          {
            'id': 'n-1',
            'title': 'BTC breaks 95k',
            'source': 'CoinDesk',
            'url': 'https://example.com',
            'published_at': '2026-12-13T09:30:00Z',
          },
        ],
        'total': 1,
        'limit': 20,
        'offset': 0,
      });
    }
    return _json(404, {'detail': 'unmocked $path'});
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object? body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: const {
    'content-type': ['application/json'],
  },
);

void main() {
  group('Module 2: Multi-Source Data Aggregation — Integration Tests', () {
    test('HttpBackendGateway loads overview, assets, candles, indicators & news', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = _MarketAdapter();
      final gw = HttpBackendGateway(
        dio: dio,
        refreshDio: dio,
      );

      final overview = (await gw.getMarketOverview()).valueOrNull!;
      expect(overview.assets.first.symbol, 'BTC');

      final assets = (await gw.getMarketAssets(tab: 'hot')).valueOrNull!;
      expect(assets.length, 2);

      final candles = (await gw.getMarketCandles('BTC')).valueOrNull!;
      expect(candles.single.c, Decimal.fromInt(95000));

      final ind = (await gw.getMarketIndicators('BTC')).valueOrNull!;
      expect(ind.signalSummary, 'buy');

      final news = (await gw.getMarketNews()).valueOrNull!;
      expect(news.items.single.title, 'BTC breaks 95k');
      gw.dispose();
    });
  });
}
