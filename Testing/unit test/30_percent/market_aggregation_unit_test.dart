import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/utils/validators.dart';
import 'package:quantachain/features/markets/domain/indicators.dart';

void main() {
  group('Module 2: Multi-Source Data Aggregation — Unit Tests', () {
    test('BinanceMarketData normalises symbol pairs cleanly', () {
      expect(BinanceMarketData.baseSymbolFromPair('BTCUSDT'), 'BTC');
      expect(BinanceMarketData.baseSymbolFromPair('ethusdt'), 'ETH');
      expect(BinanceMarketData.toPair('sol'), 'SOLUSDT');
      expect(BinanceMarketData.toPair('BTCUSDT'), 'BTCUSDT');
    });

    test('detectCandleGaps identifies missing intervals accurately', () {
      final t0 = DateTime.utc(2026, 12, 1, 0, 0);
      final contiguous = [
        CandleOut(
          t: t0,
          o: Decimal.fromInt(90000),
          h: Decimal.fromInt(90500),
          l: Decimal.fromInt(89500),
          c: Decimal.fromInt(90200),
          v: Decimal.fromInt(100),
        ),
        CandleOut(
          t: t0.add(const Duration(hours: 1)),
          o: Decimal.fromInt(90200),
          h: Decimal.fromInt(90800),
          l: Decimal.fromInt(90100),
          c: Decimal.fromInt(90600),
          v: Decimal.fromInt(120),
        ),
      ];
      expect(detectCandleGaps(contiguous, '1h'), 0);

      final gapped = [
        contiguous.first,
        CandleOut(
          t: t0.add(const Duration(hours: 4)),
          o: Decimal.fromInt(90600),
          h: Decimal.fromInt(91000),
          l: Decimal.fromInt(90400),
          c: Decimal.fromInt(90900),
          v: Decimal.fromInt(80),
        ),
      ];
      expect(detectCandleGaps(gapped, '1h'), 1);
    });

    test('Indicators.computeSma and computeEma align with input length', () {
      const prices = [10.0, 20.0, 30.0, 40.0, 50.0];
      final sma3 = Indicators.computeSma(prices, 3);
      expect(sma3.length, 5);
      expect(sma3[0], isNull);
      expect(sma3[1], isNull);
      expect(sma3[2], closeTo(20.0, 1e-6));
      expect(sma3[4], closeTo(40.0, 1e-6));

      final ema3 = Indicators.computeEma(prices, 3);
      expect(ema3[2], closeTo(20.0, 1e-6));
      expect(ema3[3], closeTo(30.0, 1e-6));
      expect(ema3[4], closeTo(40.0, 1e-6));
    });

    test('AssetRow and MarketOverview parse numeric strings safely', () {
      final row = AssetRow.fromJson(const {
        'symbol': 'BTC',
        'name': 'Bitcoin',
        'price': '95250.50',
        'change_24h_pct': '2.45',
        'volume_24h': '1800000000',
      });
      expect(row.symbol, 'BTC');
      expect(row.price, Decimal.parse('95250.50'));
      expect(row.change24hPct, Decimal.parse('2.45'));
    });
  });
}
