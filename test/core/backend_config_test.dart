import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  group('BackendConfig', () {
    test('defaults to the deployed backend', () {
      expect(BackendConfig.restBaseUrl, 'https://16.16.208.80.nip.io');
      expect(BackendConfig.wsBaseUrl, 'wss://16.16.208.80.nip.io');
    });

    test('apiBaseUrl appends the API version exactly once', () {
      expect(BackendConfig.apiVersion, '/api/v1');
      expect(BackendConfig.apiBaseUrl, 'https://16.16.208.80.nip.io/api/v1');
      expect(
        BackendConfig.apiBaseUrl.endsWith('/api/v1/api/v1'),
        isFalse,
      );
    });

    test('backendOrigin strips the API version', () {
      expect(BackendConfig.backendOrigin, 'https://16.16.208.80.nip.io');
      expect(BackendConfig.backendOrigin, isNot(contains('/api/v1')));
    });

    test('timeouts and retry policy are sane', () {
      expect(BackendConfig.connectTimeout.inSeconds, greaterThan(0));
      expect(BackendConfig.receiveTimeout.inSeconds, greaterThan(0));
      expect(BackendConfig.maxRetries, greaterThanOrEqualTo(1));
      expect(
        BackendConfig.retryMaxDelay,
        greaterThan(BackendConfig.retryBaseDelay),
      );
    });

    test('stale thresholds default to 10 s / 5 s', () {
      expect(BackendConfig.staleMarketSeconds, 10);
      expect(BackendConfig.staleQuoteSeconds, 5);
    });

    test('public Binance bases are https/wss and include a fallback', () {
      expect(BackendConfig.binanceRestBases, hasLength(greaterThanOrEqualTo(2)));
      expect(BackendConfig.binanceWsBases, hasLength(greaterThanOrEqualTo(2)));
      for (final base in BackendConfig.binanceRestBases) {
        expect(base, startsWith('https://'));
      }
      for (final base in BackendConfig.binanceWsBases) {
        expect(base, startsWith('wss://'));
      }
    });
  });

  group('Endpoints', () {
    test('static paths are absolute and version-free', () {
      const paths = [
        Endpoints.register,
        Endpoints.login,
        Endpoints.me,
        Endpoints.marketOverview,
        Endpoints.orders,
        Endpoints.notifications,
        Endpoints.adminHealth,
      ];
      for (final path in paths) {
        expect(path, startsWith('/'));
        expect(path, isNot(contains('/api/v1')));
      }
    });

    test('parameterised paths encode their arguments', () {
      expect(Endpoints.marketCandles('BTC/USDT'), '/market/assets/BTC%2FUSDT/candles');
      expect(Endpoints.wallet('0xabc'), '/onchain/wallets/0xabc');
      expect(Endpoints.order('o 1'), '/trading/orders/o%201');
      expect(Endpoints.apiKey('k/2'), '/auth/api-keys/k%2F2');
      expect(Endpoints.session('s 1'), '/auth/sessions/s%201');
    });
  });
}
