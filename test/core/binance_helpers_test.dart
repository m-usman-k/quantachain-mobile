import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  group('baseSymbolFromPair', () {
    test('strips USDT', () {
      expect(BinanceMarketData.baseSymbolFromPair('BTCUSDT'), 'BTC');
      expect(BinanceMarketData.baseSymbolFromPair('ethusdt'), 'ETH');
    });

    test('strips USD', () {
      expect(BinanceMarketData.baseSymbolFromPair('SOLUSD'), 'SOL');
    });

    test('keeps bare symbols, uppercased and trimmed', () {
      expect(BinanceMarketData.baseSymbolFromPair(' btc '), 'BTC');
      expect(BinanceMarketData.baseSymbolFromPair('ETH'), 'ETH');
    });

    test('does not strip a stable-quote-only symbol', () {
      expect(BinanceMarketData.baseSymbolFromPair('USDT'), 'USDT');
    });

    test('handles pair notation with a slash', () {
      expect(BinanceMarketData.baseSymbolFromPair('BTC/USDT'), 'BTC/');
    });
  });

  group('toPair', () {
    test('appends USDT to a base symbol', () {
      expect(BinanceMarketData.toPair('BTC'), 'BTCUSDT');
    });

    test('is idempotent for an already-USDT pair', () {
      expect(BinanceMarketData.toPair('BTCUSDT'), 'BTCUSDT');
    });

    test('lowercase input is normalised', () {
      expect(BinanceMarketData.toPair('eth'), 'ETHUSDT');
    });
  });

  group('static symbol tables', () {
    test('default symbols are all ranked and named', () {
      for (final symbol in BinanceMarketData.defaultSymbols) {
        expect(
          BinanceMarketData.canonicalSymbolRank,
          contains(symbol),
          reason: '$symbol has no canonical rank',
        );
        expect(
          BinanceMarketData.names,
          contains(symbol),
          reason: '$symbol has no display name',
        );
      }
    });

    test('ranks are unique, positive and ascending by list order', () {
      final ranks = BinanceMarketData.canonicalSymbolRank.values.toList();
      expect(ranks.toSet(), hasLength(ranks.length));
      for (final rank in ranks) {
        expect(rank, greaterThan(0));
      }
      expect(
        BinanceMarketData.canonicalSymbolRank['BTC'],
        lessThan(BinanceMarketData.canonicalSymbolRank['ETH']!),
      );
    });

    test('stable quotes include the usual USD stablecoins', () {
      expect(
        BinanceMarketData.stableQuotes,
        containsAll(['USDT', 'USDC', 'BUSD', 'FDUSD', 'TUSD', 'DAI']),
      );
    });
  });
}
