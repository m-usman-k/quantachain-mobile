import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/utils/validators.dart';

PaperOrderValidationInput _input({
  String side = 'buy',
  String type = 'market',
  String quantity = '1',
  String? limitPrice,
  String? stopPrice,
  String availableCash = '1000',
  String availablePositionQty = '10',
  String? referencePrice = '100',
}) => PaperOrderValidationInput(
  side: side,
  type: type,
  quantity: Decimal.parse(quantity),
  limitPrice: limitPrice == null ? null : Decimal.parse(limitPrice),
  stopPrice: stopPrice == null ? null : Decimal.parse(stopPrice),
  availableCash: Decimal.parse(availableCash),
  availablePositionQty: Decimal.parse(availablePositionQty),
  referencePrice: referencePrice == null ? null : Decimal.parse(referencePrice),
);

void main() {
  group('validatePaperOrder extra edges', () {
    test('limit buy checks affordability against the limit price', () {
      final notAffordable = validatePaperOrder(
        _input(type: 'limit', quantity: '2', limitPrice: '600', availableCash: '1000'),
      );
      expect(notAffordable.valid, isFalse);
      expect(notAffordable.error, contains('Insufficient virtual cash'));
    });

    test('limit buy affordable at the limit price passes', () {
      final ok = validatePaperOrder(
        _input(type: 'limit', quantity: '1', limitPrice: '600', availableCash: '1000'),
      );
      expect(ok.valid, isTrue);
    });

    test('market buy uses the reference price for affordability', () {
      final notAffordable = validatePaperOrder(
        _input(quantity: '11', referencePrice: '100', availableCash: '1000'),
      );
      expect(notAffordable.valid, isFalse);
    });

    test('market buy exactly at cash passes', () {
      final ok = validatePaperOrder(
        _input(quantity: '10', referencePrice: '100', availableCash: '1000'),
      );
      expect(ok.valid, isTrue);
    });

    test('market buy without a reference price skips the cash check', () {
      final ok = validatePaperOrder(
        _input(quantity: '1000', referencePrice: null, availableCash: '1'),
      );
      expect(ok.valid, isTrue);
    });

    test('zero reference price skips the cash check', () {
      final ok = validatePaperOrder(
        _input(quantity: '1000', referencePrice: '0', availableCash: '1'),
      );
      expect(ok.valid, isTrue);
    });

    test('sell exactly the available position passes', () {
      final ok = validatePaperOrder(
        _input(side: 'sell', quantity: '10', availablePositionQty: '10'),
      );
      expect(ok.valid, isTrue);
    });

    test('sell more than the position reports the available amount', () {
      final bad = validatePaperOrder(
        _input(side: 'sell', quantity: '11', availablePositionQty: '10'),
      );
      expect(bad.valid, isFalse);
      expect(bad.error, contains('10'));
    });

    test('stop-loss buy with a trigger price passes', () {
      final ok = validatePaperOrder(
        _input(type: 'stop_loss', stopPrice: '95', quantity: '1'),
      );
      expect(ok.valid, isTrue);
    });

    test('stop-loss with zero trigger is rejected', () {
      final bad = validatePaperOrder(
        _input(type: 'stop_loss', stopPrice: '0'),
      );
      expect(bad.valid, isFalse);
      expect(bad.error, contains('Stop trigger'));
    });

    test('first failing rule wins: bad quantity before bad limit price', () {
      final bad = validatePaperOrder(
        _input(quantity: '0', type: 'limit'),
      );
      expect(bad.error, contains('Quantity'));
    });

    test('eight decimal places are allowed, nine are not', () {
      final ok = validatePaperOrder(_input(quantity: '0.12345678'));
      expect(ok.valid, isTrue);
      final bad = validatePaperOrder(_input(quantity: '0.123456789'));
      expect(bad.valid, isFalse);
      expect(bad.error, contains('8 decimal'));
    });
  });

  group('detectCandleGaps extra edges', () {
    CandleOut candle(DateTime t) => CandleOut(
      t: t,
      o: Decimal.one,
      h: Decimal.one,
      l: Decimal.one,
      c: Decimal.one,
      v: Decimal.one,
      qv: Decimal.one,
      n: 1,
      closed: true,
    );

    test('unknown interval returns zero', () {
      final t = DateTime.utc(2026, 1, 1);
      expect(
        detectCandleGaps([candle(t), candle(t.add(const Duration(hours: 9)))], '7h'),
        0,
      );
    });

    test('fewer than two candles returns zero', () {
      expect(detectCandleGaps(<CandleOut>[], '1h'), 0);
      expect(detectCandleGaps([candle(DateTime.utc(2026))], '1h'), 0);
    });

    test('regular series has no gaps', () {
      final start = DateTime.utc(2026, 1, 1);
      final candles = [
        for (var i = 0; i < 5; i++) candle(start.add(Duration(hours: i))),
      ];
      expect(detectCandleGaps(candles, '1h'), 0);
    });

    test('a 1.5x step is not yet a gap, 2x is', () {
      final start = DateTime.utc(2026, 1, 1);
      expect(
        detectCandleGaps(
          [candle(start), candle(start.add(const Duration(minutes: 90)))],
          '1h',
        ),
        0,
      );
      expect(
        detectCandleGaps(
          [candle(start), candle(start.add(const Duration(hours: 2)))],
          '1h',
        ),
        1,
      );
    });

    test('counts multiple gaps', () {
      final start = DateTime.utc(2026, 1, 1);
      final candles = [
        candle(start),
        candle(start.add(const Duration(hours: 3))),
        candle(start.add(const Duration(hours: 5))),
      ];
      expect(detectCandleGaps(candles, '1h'), 2);
    });
  });

  group('isForecastExpired extra edges', () {
    final now = DateTime.utc(2026, 6, 1);

    test('null target is not expired', () {
      expect(isForecastExpired(null, now: now), isFalse);
    });

    test('past target is expired', () {
      expect(
        isForecastExpired(now.subtract(const Duration(minutes: 1)), now: now),
        isTrue,
      );
    });

    test('future target is not expired', () {
      expect(
        isForecastExpired(now.add(const Duration(minutes: 1)), now: now),
        isFalse,
      );
    });

    test('non-UTC target is compared in UTC', () {
      final local = now.add(const Duration(hours: 1)).toLocal();
      expect(isForecastExpired(local, now: now), isFalse);
    });
  });
}
