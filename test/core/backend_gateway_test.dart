import 'dart:async';
import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/errors/failure.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this.onFetch);

  final Future<ResponseBody> Function(RequestOptions options) onFetch;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int status, Object? body) => ResponseBody.fromString(
  body == null ? '' : jsonEncode(body),
  status,
  headers: {
    'content-type': ['application/json'],
  },
);

Map<String, dynamic> _authBody() => {
  'mfa_required': false,
  'mfa_token': null,
  'tokens': {
    'access_token': 'access-1',
    'refresh_token': 'refresh-1',
    'token_type': 'bearer',
    'expires_in': 1800,
  },
  'user': {
    'id': 'u-1',
    'email': 'researcher@example.com',
    'full_name': 'Researcher One',
    'role': 'user',
    'is_active': true,
    'is_verified': true,
    'mfa_enabled': false,
    'preferences': {
      'timezone': 'UTC',
      'favorite_symbols': ['BTC', 'ETH'],
      'notifications': {'push_enabled': true, 'min_whale_usd': 5000000},
    },
    'created_at': '2026-01-01T00:00:00Z',
  },
};

final _assetRow = {
  'symbol': 'BTC',
  'name': 'Bitcoin',
  'image_url': null,
  'rank': 1,
  'price': 47564.02,
  'change_1h_pct': 0.12,
  'change_24h_pct': 0.6928,
  'change_7d_pct': 3.07,
  'market_cap': 940000000000.0,
  'volume_24h': 254674700.46,
  'high_24h': 48000.0,
  'low_24h': 46000.0,
  'price_updated_at': '2026-12-12T05:30:30Z',
  'sentiment': {'index': 50.0, 'label': 'neutral', 'score': 0.0},
};

Future<ResponseBody> _route(RequestOptions o) async {
  final path = o.path;
  if (o.method == 'POST' && path == '/auth/login') {
    return _jsonResponse(200, _authBody());
  }
  if (o.method == 'GET' && path == '/auth/me') {
    return _jsonResponse(200, _authBody()['user']);
  }
  if (o.method == 'GET' && path == '/market/overview') {
    return _jsonResponse(200, {
      'pulse': {
        'fear_greed_value': 62,
        'fear_greed_label': 'Greed',
        'total_market_cap_usd': 2350000000000,
        'total_volume_24h_usd': 98000000000,
        'btc_dominance_pct': 54.2,
        'updated_at': '2026-12-12T05:00:00Z',
      },
      'assets': [_assetRow],
      'global_sentiment': {'index': 55, 'label': 'greed', 'score': 0.2},
      'ingestion_active': true,
      'generated_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/market/assets') {
    return _jsonResponse(200, [_assetRow]);
  }
  if (o.method == 'GET' && path == '/market/assets/BTC/candles') {
    return _jsonResponse(200, {
      'symbol': 'BTC',
      'interval': '1h',
      'count': 2,
      'candles': [
        {
          't': '2026-12-12T05:00:00Z',
          'o': 47000.0,
          'h': 47600.0,
          'l': 46900.0,
          'c': 47564.02,
          'v': 12.5,
          'qv': 590000.0,
          'n': 42,
          'closed': true,
        },
        {
          't': '2026-12-12T06:00:00Z',
          'o': 47564.02,
          'h': 47800.0,
          'l': 47500.0,
          'c': 47700.0,
          'v': 9.5,
          'qv': 450000.0,
          'n': 31,
          'closed': true,
        },
      ],
    });
  }
  if (o.method == 'GET' && path == '/market/assets/BTC/indicators') {
    return _jsonResponse(200, {
      'symbol': 'BTC',
      'interval': '1h',
      'candle_count': 120,
      'indicators': {
        'close': 47564.02,
        'sma_20': 46900.1,
        'ema_50': 45840.2,
        'rsi_14': 58.4,
        'macd_line': 186.4,
        'volatility_24h_pct': 2.14,
      },
      'signal_summary': 'bullish',
      'reasons': ['Price above SMA(20).'],
      'as_of': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/market/assets/BTC/depth') {
    return _jsonResponse(200, {
      'symbol': 'BTC',
      'pair': 'BTC/USDT',
      'bids': [
        {'price': 47000.0, 'amount': 0.5},
      ],
      'asks': [
        {'price': 47100.0, 'amount': 0.4},
      ],
      'best_bid': 47000.0,
      'best_ask': 47100.0,
      'mid': 47050.0,
      'spread': 100.0,
      'spread_pct': 0.21,
      'source': 'backend',
      'updated_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/trading/mode') {
    return _jsonResponse(200, {
      'paper': true,
      'live_enabled': false,
      'supported_exchanges': ['paper'],
      'default_exchange': 'paper',
      'quote_asset': 'USDT',
      'paper_starting_balance': 100000,
      'paper_fee_rate': 0.001,
      'paper_slippage_bps': 5,
      'order_types': ['market', 'limit', 'stop_loss'],
    });
  }
  if (o.method == 'GET' && path == '/trading/portfolio') {
    return _jsonResponse(200, {
      'mode': 'paper',
      'quote_asset': 'USDT',
      'cash': 85000.0,
      'positions_value': 15000.0,
      'equity': 100000.0,
      'unrealized_pnl': 500.0,
      'unrealized_pnl_pct': 3.4,
      'realized_pnl': 120.0,
      'fees_paid': 2.0,
      'starting_balance': 100000.0,
      'total_return_pct': 0.12,
      'day_change_pct': 1.5,
      'equity_high_water': 101000.0,
      'drawdown_pct': 1.0,
      'positions': [
        {
          'symbol': 'BTC',
          'quantity': 0.2,
          'avg_entry_price': 45000.0,
          'current_price': 47564.02,
          'market_value': 9512.8,
          'unrealized_pnl': 512.8,
          'unrealized_pnl_pct': 5.7,
          'realized_pnl': 0.0,
          'allocation_pct': 63.4,
        },
      ],
      'allocation': [
        {'symbol': 'BTC', 'pct': 63.4, 'value': 9512.8},
      ],
      'updated_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/trading/portfolio/history') {
    return _jsonResponse(200, {
      'points': [
        {
          'ts': '2026-12-11T00:00:00Z',
          'equity': 99000,
          'cash': 85000,
          'positions_value': 14000,
          'unrealized_pnl': 400,
          'realized_pnl': 100,
        },
      ],
    });
  }
  if (o.method == 'POST' && path == '/trading/orders') {
    return _jsonResponse(201, {
      'id': 'srv-1',
      'mode': 'paper',
      'exchange': 'paper',
      'symbol': 'BTC',
      'pair': 'BTC/USDT',
      'side': 'buy',
      'type': 'limit',
      'quantity': 0.001,
      'price': 40000.0,
      'stop_price': null,
      'status': 'open',
      'filled_quantity': 0.0,
      'remaining_quantity': 0.001,
      'avg_fill_price': null,
      'fee': 0.04,
      'fee_asset': 'USDT',
      'client_order_id': 'qc_test_1',
      'created_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/trading/orders') {
    return _jsonResponse(200, {
      'items': [
        {
          'id': 'srv-1',
          'mode': 'paper',
          'exchange': 'paper',
          'symbol': 'BTC',
          'pair': 'BTC/USDT',
          'side': 'buy',
          'type': 'limit',
          'quantity': 0.001,
          'price': 40000.0,
          'status': 'partially_filled',
          'filled_quantity': 0.0004,
          'remaining_quantity': 0.0006,
          'avg_fill_price': 39999.5,
          'fee': 0.02,
          'fee_asset': 'USDT',
          'client_order_id': 'qc_test_1',
          'created_at': '2026-12-12T05:00:00Z',
        },
      ],
      'total': 1,
      'limit': 25,
      'offset': 0,
    });
  }
  if (o.method == 'DELETE' && path == '/trading/orders/srv-1') {
    return _jsonResponse(200, {
      'id': 'srv-1',
      'mode': 'paper',
      'exchange': 'paper',
      'symbol': 'BTC',
      'pair': 'BTC/USDT',
      'side': 'buy',
      'type': 'limit',
      'quantity': 0.001,
      'price': 40000.0,
      'status': 'canceled',
      'filled_quantity': 0.0,
      'remaining_quantity': 0.001,
      'fee': 0.0,
      'fee_asset': 'USDT',
      'client_order_id': 'qc_test_1',
      'created_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'POST' && path == '/research/chat/quick') {
    return _jsonResponse(200, {
      'session': {
        'id': 's-1',
        'title': 'BTC outlook',
        'model': 'quantachain-research',
        'message_count': 2,
        'pinned': false,
        'archived': false,
        'created_at': '2026-12-12T05:00:00Z',
      },
      'user_message': {
        'id': 'm-1',
        'role': 'user',
        'content': 'BTC outlook?',
        'created_at': '2026-12-12T05:00:00Z',
      },
      'assistant_message': {
        'id': 'm-2',
        'role': 'assistant',
        'content': 'Constructive while above support.',
        'model': 'quantachain-research',
        'created_at': '2025-12-12T05:00:05Z',
      },
    });
  }
  if (o.method == 'GET' && path == '/notifications') {
    return _jsonResponse(200, {
      'items': [
        {
          'id': 'notif-1',
          'type': 'whale',
          'title': 'Whale inflow',
          'body': '1,250 BTC moved.',
          'severity': 'info',
          'data': {'symbol': 'BTC'},
          'read_at': null,
          'created_at': '2026-12-12T05:00:00Z',
        },
      ],
      'total': 1,
      'limit': 25,
      'offset': 0,
    });
  }
  if (o.method == 'GET' && path == '/notifications/unread-count') {
    return _jsonResponse(200, {'unread': 3});
  }
  if (o.method == 'POST' && path == '/notifications/notif-1/read') {
    return _jsonResponse(200, {
      'id': 'notif-1',
      'type': 'whale',
      'title': 'Whale inflow',
      'body': '1,250 BTC moved.',
      'severity': 'info',
      'data': {},
      'read_at': '2026-12-12T06:00:00Z',
      'created_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'POST' && path == '/fraud/scan') {
    return _jsonResponse(200, {
      'id': 'scan-1',
      'user_id': 'u-1',
      'chain': 'eth',
      'address': '0xabc',
      'verified': true,
      'is_proxy': false,
      'kind': 'token',
      'findings': [
        {
          'id': 'f-1',
          'title': 'Unprotected mint',
          'severity': 'critical',
          'category': 'access_control',
          'description': 'Anyone can mint.',
          'recommendation': 'Restrict minting.',
          'lines': [42],
        },
      ],
      'risk_score': 88,
      'risk_label': 'critical',
      'duration_ms': 1200,
      'created_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/admin/overview') {
    return _jsonResponse(200, {
      'sources_connected': 4,
      'sources_total': 5,
      'events_per_minute': 32.5,
      'uptime_pct_24h': 99.8,
      'registered_users': 128,
      'users_growth_30d_pct': 8.2,
      'active_users_24h': 24,
      'open_alerts_24h': 6,
      'generated_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/admin/jobs') {
    return _jsonResponse(200, [
      {
        'name': 'market_ingestion',
        'module': 'market',
        'interval_seconds': 60,
        'enabled': true,
        'paused': false,
        'running': false,
        'run_count': 10,
        'error_count': 1,
      },
    ]);
  }
  if (o.method == 'POST' && path == '/admin/jobs/market_ingestion/pause') {
    return _jsonResponse(200, {
      'name': 'market_ingestion',
      'module': 'market',
      'interval_seconds': 60,
      'enabled': true,
      'paused': true,
      'running': false,
      'run_count': 10,
      'error_count': 1,
    });
  }
  if (o.method == 'GET' && path == '/admin/users') {
    return _jsonResponse(200, {
      'items': [
        {
          'id': 'u-2',
          'email': 'admin@example.com',
          'full_name': 'Admin',
          'role': 'admin',
          'is_active': true,
          'is_verified': true,
          'mfa_enabled': true,
          'oauth_providers': <String>[],
          'api_keys': 2,
          'login_count': 9,
          'last_login_at': '2026-12-11T05:00:00Z',
          'created_at': '2026-01-01T00:00:00Z',
          'locked_until': null,
        },
      ],
      'total': 1,
      'limit': 25,
      'offset': 0,
    });
  }
  if (o.method == 'PATCH' && path == '/admin/users/u-2') {
    return _jsonResponse(200, {
      'id': 'u-2',
      'email': 'admin@example.com',
      'role': 'user',
      'is_active': true,
      'is_verified': true,
      'mfa_enabled': true,
      'api_keys': 2,
      'login_count': 9,
      'created_at': '2026-01-01T00:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/admin/audit-logs/verify') {
    return _jsonResponse(200, {'valid': true, 'checked': 5});
  }
  if (o.method == 'GET' && path == '/admin/audit-logs/export') {
    return ResponseBody.fromString(
      'seq,action\n1,login\n',
      200,
      headers: {
        'content-type': ['text/plain'],
      },
    );
  }
  if (o.method == 'GET' && path == '/market/ingestion') {
    return _jsonResponse(200, {
      'sources': [
        {
          'name': 'coingecko',
          'label': 'CoinGecko',
          'kind': 'market',
          'engine': 'http',
          'description': 'Market prices',
          'status': 'connected',
          'enabled': true,
          'events_total': 120,
          'events_per_minute': 4.5,
          'error_count': 0,
          'restarts': 0,
          'stale': false,
        },
      ],
      'events_per_minute': 4.5,
      'avg_latency_ms': 180,
      'worker_online': true,
      'ticks_last_hour': 240,
      'generated_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/auth/kyc/status') {
    return _jsonResponse(200, {
      'kyc_status': 'pending',
      'kyc_verified_at': null,
      'latest_submission': {
        'id': 'kyc-1',
        'status': 'pending',
        'legal_full_name': 'Researcher One',
        'date_of_birth': '1995-04-12',
        'nationality': 'PK',
        'country_of_residence': 'PK',
        'address_line': '1 University Road',
        'city': 'Islamabad',
        'postal_code': '44000',
        'id_type': 'passport',
        'id_number': 'AB1234567',
        'source_of_funds': 'salary',
        'submitted_at': '2026-12-12T05:00:00Z',
        'reviewed_at': null,
        'review_notes': null,
        'rejection_reason': null,
      },
    });
  }
  if (o.method == 'POST' && path == '/auth/kyc/submit') {
    return _jsonResponse(201, {
      'id': 'kyc-2',
      'status': 'pending',
      'legal_full_name': 'Researcher One',
      'date_of_birth': '1995-04-12',
      'nationality': 'PK',
      'country_of_residence': 'PK',
      'address_line': '1 University Road',
      'city': 'Islamabad',
      'postal_code': '44000',
      'id_type': 'passport',
      'id_number': 'AB1234567',
      'source_of_funds': 'salary',
      'submitted_at': '2026-12-12T06:00:00Z',
    });
  }
  if (o.method == 'GET' && path == '/admin/kyc') {
    return _jsonResponse(200, {
      'items': [
        {
          'id': 'kyc-1',
          'user_id': 'u-1',
          'user_email': 'researcher@example.com',
          'status': 'pending',
          'legal_full_name': 'Researcher One',
          'date_of_birth': '1995-04-12',
          'nationality': 'PK',
          'country_of_residence': 'PK',
          'address_line': '1 University Road',
          'city': 'Islamabad',
          'postal_code': '44000',
          'id_type': 'passport',
          'id_number': 'AB1234567',
          'id_front_data': null,
          'id_back_data': null,
          'selfie_data': null,
          'source_of_funds': 'salary',
          'submitted_at': '2026-12-12T05:00:00Z',
          'reviewed_at': null,
          'reviewed_by': null,
          'reviewer_email': null,
          'review_notes': null,
          'rejection_reason': null,
        },
      ],
      'total': 1,
      'limit': 25,
      'offset': 0,
    });
  }
  if (o.method == 'GET' && path == '/admin/kyc/kyc-1') {
    return _jsonResponse(200, {
      'id': 'kyc-1',
      'user_id': 'u-1',
      'user_email': 'researcher@example.com',
      'status': 'pending',
      'legal_full_name': 'Researcher One',
      'date_of_birth': '1995-04-12',
      'nationality': 'PK',
      'country_of_residence': 'PK',
      'address_line': '1 University Road',
      'city': 'Islamabad',
      'postal_code': '44000',
      'id_type': 'passport',
      'id_number': 'AB1234567',
      'source_of_funds': 'salary',
      'submitted_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'POST' && path == '/admin/kyc/kyc-1/review') {
    return _jsonResponse(200, {
      'id': 'kyc-1',
      'user_id': 'u-1',
      'user_email': 'researcher@example.com',
      'status': 'approved',
      'legal_full_name': 'Researcher One',
      'date_of_birth': '1995-04-12',
      'nationality': 'PK',
      'country_of_residence': 'PK',
      'address_line': '1 University Road',
      'city': 'Islamabad',
      'postal_code': '44000',
      'id_type': 'passport',
      'id_number': 'AB1234567',
      'source_of_funds': 'salary',
      'submitted_at': '2026-12-12T05:00:00Z',
      'reviewed_at': '2026-12-12T07:00:00Z',
      'reviewer_email': 'admin@example.com',
    });
  }
  if (o.method == 'GET' && path == '/admin/dataset/collections') {
    return _jsonResponse(200, [
      {
        'name': 'users',
        'count': 128,
        'is_timeseries': false,
        'sample_fields': ['id', 'email'],
      },
    ]);
  }
  if (o.method == 'GET' && path == '/admin/dataset/users') {
    return _jsonResponse(200, {
      'collection': 'users',
      'items': [
        {'id': 'u-1', 'email': 'researcher@example.com'},
      ],
      'total': 128,
      'page': 1,
      'page_size': 25,
      'pages': 6,
      'fields': ['id', 'email'],
    });
  }
  if (o.method == 'GET' && path == '/admin/dataset/users/export') {
    return ResponseBody.fromString(
      'id,email\nu-1,researcher@example.com\n',
      200,
      headers: {
        'content-type': ['text/csv'],
      },
    );
  }
  if (o.method == 'GET' && path == '/admin/feeds/live') {
    return _jsonResponse(200, {
      'items': [
        {
          'id': 'feed-1',
          'platform': 'rss',
          'source_name': 'CoinDesk',
          'title': 'Bitcoin ETF inflows hit a weekly record',
          'summary': 'Spot ETF inflows rose.',
          'url': 'https://example.com/news/1',
          'author': null,
          'symbols': ['BTC'],
          'sentiment_label': 'positive',
          'sentiment_score': 0.42,
          'published_at': '2026-12-12T04:00:00Z',
          'community': null,
          'score': null,
          'comments': null,
        },
      ],
      'platform_counts_24h': {'rss': 48, 'reddit': 12},
      'sources': [
        {'platform': 'rss', 'online': true},
      ],
      'generated_at': '2026-12-12T05:00:00Z',
    });
  }
  if (o.method == 'GET' &&
      path == '/trading/exchange-keys/cred-1/deposit-address') {
    return _jsonResponse(200, {
      'coin': 'USDT',
      'network': 'TRC20',
      'address': 'TDemoAddress123456',
      'tag': null,
      'exchange': 'binance',
    });
  }
  return _jsonResponse(404, {'message': 'unmocked ${o.method} $path'});
}

void main() {
  late HttpBackendGateway gw;
  late _MockHttpAdapter adapter;

  setUp(() {
    adapter = _MockHttpAdapter(_route);
    final dio = Dio(BaseOptions(baseUrl: 'http://live.test/api/v1'))
      ..httpClientAdapter = adapter;
    gw = HttpBackendGateway(dio: dio, refreshDio: dio);
  });

  tearDown(() => gw.dispose());

  test('login parses AuthResponse, user preferences and tokens', () async {
    final result = await gw.login(
      email: 'researcher@example.com',
      password: 'Secret123',
    );
    final auth = result.valueOrNull!;
    expect(auth.mfaRequired, isFalse);
    expect(auth.tokens!.accessToken, 'access-1');
    expect(auth.user!.fullName, 'Researcher One');
    expect(auth.user!.preferences.notifications.minWhaleUsd, 5000000);
  });

  test(
    'market overview, assets, candles, indicators and depth normalise',
    () async {
      gw.setTokens(const TokenPair(accessToken: 'a', refreshToken: 'r'));

      final overview = (await gw.getMarketOverview()).valueOrNull!;
      expect(overview.pulse.btcDominancePct, Decimal.parse('54.2'));
      expect(overview.assets.single.symbol, 'BTC');

      final rows = (await gw.getMarketAssets()).valueOrNull!;
      expect(rows.single.price, Decimal.parse('47564.02'));
      expect(rows.single.change24hPct, Decimal.parse('0.6928'));
      expect(rows.single.priceUpdatedAt!.isUtc, isTrue);

      final candles = (await gw.getMarketCandles('BTC')).valueOrNull!;
      expect(candles, hasLength(2));
      expect(candles.last.c, Decimal.parse('47700.0'));

      final indicators = (await gw.getMarketIndicators('BTC')).valueOrNull!;
      expect(indicators.signalSummary, 'bullish');
      expect(indicators.indicators.rsi14, Decimal.parse('58.4'));

      final depth = (await gw.getMarketDepth('BTC')).valueOrNull!;
      expect(depth.bestBid, Decimal.parse('47000.0'));
      expect(depth.spreadPct, Decimal.parse('0.21'));
    },
  );

  test('trading mode, portfolio, order placement and cancel parse', () async {
    gw.setTokens(const TokenPair(accessToken: 'a', refreshToken: 'r'));

    final mode = (await gw.getTradingMode()).valueOrNull!;
    expect(mode.liveEnabled, isFalse);
    expect(mode.paperFeeRate, Decimal.parse('0.001'));

    final portfolio = (await gw.getPortfolio()).valueOrNull!;
    expect(portfolio.equity, Decimal.parse('100000.0'));
    expect(portfolio.positions.single.quantity, Decimal.parse('0.2'));

    final history = (await gw.getPortfolioHistory()).valueOrNull!;
    expect(history.single.equity, Decimal.parse('99000'));

    final placed = (await gw.placeOrder(
      OrderCreateInput(
        symbol: 'BTC',
        side: 'buy',
        type: 'limit',
        quantity: Decimal.parse('0.001'),
        price: Decimal.parse('40000'),
        clientOrderId: 'qc_test_1',
      ),
    )).valueOrNull!;
    expect(placed.clientOrderId, 'qc_test_1');
    expect(placed.status, 'open');

    final body =
        adapter.requests.lastWhere((r) => r.method == 'POST').data
            as Map<String, dynamic>;
    expect(body['client_order_id'], 'qc_test_1');
    expect(body['mode'], 'paper');
    expect(body['quantity'], 0.001);

    final orders = (await gw.getOrders()).valueOrNull!.items;
    expect(orders.single.status, 'partially_filled');

    final cancelled = (await gw.cancelOrder('srv-1')).valueOrNull!;
    expect(cancelled.status, 'canceled');
  });

  test('research quick chat and notifications parse', () async {
    gw.setTokens(const TokenPair(accessToken: 'a', refreshToken: 'r'));

    final reply = (await gw.quickChat('BTC outlook?')).valueOrNull!;
    expect(reply.session.id, 's-1');
    expect(reply.assistantMessage.content, contains('Constructive'));

    final page = (await gw.getNotifications()).valueOrNull!;
    expect(page.items.single.title, 'Whale inflow');

    final unread = (await gw.getUnreadNotificationCount()).valueOrNull!;
    expect(unread, 3);

    final read = (await gw.markNotificationRead('notif-1')).valueOrNull!;
    expect(read.isRead, isTrue);
  });

  test('scan returns findings and severity', () async {
    gw.setTokens(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    final scan = (await gw.scanContract(
      chain: 'eth',
      address: '0xabc',
    )).valueOrNull!;
    expect(scan.riskScore, 88);
    expect(scan.findings.single.title, 'Unprotected mint');
    expect(scan.findings.single.severity, 'critical');
  });

  test('maps HTTP statuses to sealed failures', () async {
    final errorAdapter = _MockHttpAdapter(
      (o) async => _jsonResponse(422, {
        'error': {
          'code': 'validation_failed',
          'message': 'Validation failed',
          'details': {
            'errors': [
              {
                'loc': ['body', 'email'],
                'msg': 'Invalid email',
              },
            ],
          },
        },
      }),
    );
    final dio = Dio(BaseOptions(baseUrl: 'http://live.test/api/v1'))
      ..httpClientAdapter = errorAdapter;
    final errorGw = HttpBackendGateway(dio: dio, refreshDio: dio);
    addTearDown(errorGw.dispose);

    final result = await errorGw.login(email: 'x', password: 'y');
    final failure = result.errorOrNull;
    expect(failure, isA<ValidationFailure>());
    expect(
      (failure as ValidationFailure).fieldErrors['email'],
      'Invalid email',
    );
  });

  test('admin console endpoints parse and mutate', () async {
    gw.setTokens(const TokenPair(accessToken: 'a', refreshToken: 'r'));

    final overview = (await gw.getAdminOverview()).valueOrNull!;
    expect(overview.sourcesConnected, 4);
    expect(overview.eventsPerMinute, Decimal.parse('32.5'));
    expect(overview.registeredUsers, 128);

    final jobs = (await gw.getJobs()).valueOrNull!;
    expect(jobs.single.name, 'market_ingestion');
    expect(jobs.single.paused, isFalse);

    final paused = (await gw.pauseJob('market_ingestion')).valueOrNull!;
    expect(paused.paused, isTrue);

    final users = (await gw.getAdminUsers()).valueOrNull!;
    expect(users.items.single.email, 'admin@example.com');
    expect(users.items.single.isAdmin, isTrue);

    final updated = (await gw.updateUser('u-2', role: 'user')).valueOrNull!;
    expect(updated.role, 'user');
    expect(adapter.requests.lastWhere((r) => r.method == 'PATCH').data, {
      'role': 'user',
    });

    final verify = (await gw.verifyAuditChain()).valueOrNull!;
    expect(verify.valid, isTrue);
    expect(verify.checked, 5);

    final exported = (await gw.exportAudit('csv')).valueOrNull!;
    expect(exported, contains('seq,action'));

    final ingestion = (await gw.getIngestion()).valueOrNull!;
    expect(ingestion.workerOnline, isTrue);
    expect(ingestion.sources.single.label, 'CoinGecko');
    expect(ingestion.sources.single.eventsPerMinute, Decimal.parse('4.5'));
  });

  test('KYC, dataset explorer, live feeds and deposit address parse', () async {
    gw.setTokens(const TokenPair(accessToken: 'a', refreshToken: 'r'));

    final kycStatus = (await gw.getKycStatus()).valueOrNull!;
    expect(kycStatus.kycStatus, 'pending');
    expect(kycStatus.latestSubmission!.idNumber, 'AB1234567');

    final submitted = (await gw.submitKyc(
      const KycSubmitRequest(
        legalFullName: 'Researcher One',
        dateOfBirth: '1995-04-12',
        nationality: 'PK',
        countryOfResidence: 'PK',
        addressLine: '1 University Road',
        city: 'Islamabad',
        postalCode: '44000',
        idType: 'passport',
        idNumber: 'AB1234567',
        idFrontData: 'ZGVtbw==',
        selfieData: 'ZGVtbw==',
        sourceOfFunds: 'salary',
      ),
    )).valueOrNull!;
    expect(submitted.status, 'pending');

    final submissions = (await gw.getKycSubmissions()).valueOrNull!;
    expect(submissions.items.single.userEmail, 'researcher@example.com');

    final detail = (await gw.getKycSubmission('kyc-1')).valueOrNull!;
    expect(detail.id, 'kyc-1');

    final reviewed = (await gw.reviewKyc(
      'kyc-1',
      decision: 'approve',
      reviewNotes: 'Looks good',
    )).valueOrNull!;
    expect(reviewed.status, 'approved');
    final reviewBody =
        adapter.requests
                .lastWhere(
                  (r) => r.method == 'POST' && r.path.endsWith('/review'),
                )
                .data
            as Map<String, dynamic>;
    expect(reviewBody['decision'], 'approve');
    expect(reviewBody['review_notes'], 'Looks good');

    final collections = (await gw.getDatasetCollections()).valueOrNull!;
    expect(collections.single.name, 'users');
    expect(collections.single.count, 128);

    final dataset = (await gw.getDatasetPage('users')).valueOrNull!;
    expect(dataset.total, 128);
    expect(dataset.items.single['email'], 'researcher@example.com');

    final exported = (await gw.exportDataset(
      'users',
      format: 'csv',
    )).valueOrNull!;
    expect(exported, contains('id,email'));

    final feeds = (await gw.getLiveFeeds()).valueOrNull!;
    expect(feeds.items.single.platform, 'rss');
    expect(feeds.platformCounts24h['rss'], 48);

    final deposit = (await gw.getDepositAddress('cred-1')).valueOrNull!;
    expect(deposit.network, 'TRC20');
    expect(deposit.address, 'TDemoAddress123456');
  });

  test('single-flight refresh retries concurrent 401s once', () async {
    var refreshCalls = 0;
    var protectedCalls = 0;
    final refreshAdapter = _MockHttpAdapter((o) async {
      if (o.path == '/auth/refresh') {
        refreshCalls++;
        await Future<void>.delayed(const Duration(milliseconds: 10));
        return _jsonResponse(200, {
          'access_token': 'access-2',
          'refresh_token': 'refresh-2',
        });
      }
      protectedCalls++;
      final auth = o.headers['Authorization'];
      if (auth == 'Bearer access-1') {
        return _jsonResponse(401, {'message': 'expired'});
      }
      return _jsonResponse(200, [_assetRow]);
    });
    final dio = Dio(BaseOptions(baseUrl: 'http://live.test/api/v1'))
      ..httpClientAdapter = refreshAdapter;
    final refreshGw = HttpBackendGateway(dio: dio, refreshDio: dio);
    addTearDown(refreshGw.dispose);
    refreshGw.setTokens(
      const TokenPair(accessToken: 'access-1', refreshToken: 'refresh-1'),
    );

    final results = await Future.wait([
      refreshGw.getMarketAssets(),
      refreshGw.getMarketAssets(),
      refreshGw.getMarketAssets(),
    ]);

    expect(results.every((r) => r.isSuccess), isTrue);
    expect(refreshCalls, 1);
    expect(protectedCalls, 6); // 3 failures + 3 retries
    expect(refreshGw.tokens!.accessToken, 'access-2');
  });
}
