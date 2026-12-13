import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

class _FullAppAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path.replaceFirst('/api/v1', '');
    if (path == '/onchain/transfers') {
      return _json(200, {'items': [], 'total': 0, 'limit': 25, 'offset': 0});
    }
    if (path == '/sentiment/overview') {
      return _json(200, {
        'vibe_index': 64.5,
        'score': 0.65,
        'label': 'bullish',
        'change_24h': 1.2,
        'sample_size': 600,
        'fear_greed_index': 62,
        'fear_greed_label': 'Greed',
        'top_bullish': [],
        'top_bearish': [],
        'updated_at': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/predictions/BTC') {
      return _json(200, {
        'symbol': 'BTC',
        'current_price': 95000,
        'horizons': [],
        'updated_at': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/fraud/stats') {
      return _json(200, {
        'total_scans': 14,
        'high_risk_count': 2,
        'open_alerts': 1,
        'blacklisted_addresses': 5,
      });
    }
    if (path == '/research/chat/quick') {
      return _json(200, {
        'session': {
          'id': 'cs-1',
          'title': 'Quick chat',
          'created_at': '2026-12-13T10:00:00Z',
          'updated_at': '2026-12-13T10:00:00Z',
        },
        'user_message': {
          'id': 'm-1',
          'role': 'user',
          'content': 'Analyze BTC',
          'created_at': '2026-12-13T10:00:00Z',
        },
        'assistant_message': {
          'id': 'm-2',
          'role': 'assistant',
          'content': 'BTC shows strong support at 92k.',
          'created_at': '2026-12-13T10:00:00Z',
        },
      });
    }
    if (path == '/notifications/unread-count') {
      return _json(200, {'unread': 3});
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
  group('Full Application (Remaining 70% Modules) — Integration Tests', () {
    test('HttpBackendGateway integrates On-chain, Sentiment, Forecasts, Risk, Research & Alerts', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = _FullAppAdapter();
      final gw = HttpBackendGateway(
        dio: dio,
        refreshDio: dio,
      );
      gw.setTokens(const TokenPair(accessToken: 'tok', refreshToken: 'ref'));

      expect((await gw.getOnchainTransfers()).isSuccess, isTrue);
      expect((await gw.getSentimentOverview()).valueOrNull?.label, 'bullish');
      expect((await gw.getPrediction('BTC')).isSuccess, isTrue);
      expect((await gw.getFraudStats()).valueOrNull?.totalScans, 14);
      expect(
        (await gw.quickChat('Analyze BTC')).valueOrNull?.assistantMessage.content,
        contains('BTC'),
      );
      expect((await gw.getUnreadNotificationCount()).valueOrNull, 3);
      gw.dispose();
    });
  });
}
