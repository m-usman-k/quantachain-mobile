import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/utils/formatters.dart';
import 'package:quantachain/core/utils/validators.dart';

void main() {
  group('validatePaperOrder', () {
    PaperOrderValidation check({
      String side = 'buy',
      String type = 'market',
      String quantity = '1',
      String? limitPrice,
      String? stopPrice,
      String cash = '1000',
      String positionQty = '0',
      String? referencePrice = '100',
    }) => validatePaperOrder(
      PaperOrderValidationInput(
        side: side,
        type: type,
        quantity: Decimal.parse(quantity),
        limitPrice: limitPrice == null ? null : Decimal.parse(limitPrice),
        stopPrice: stopPrice == null ? null : Decimal.parse(stopPrice),
        availableCash: Decimal.parse(cash),
        availablePositionQty: Decimal.parse(positionQty),
        referencePrice: referencePrice == null
            ? null
            : Decimal.parse(referencePrice),
      ),
    );

    test('accepts a valid market buy', () {
      expect(check().valid, isTrue);
    });

    test('rejects zero and negative quantity', () {
      expect(check(quantity: '0').error, 'Quantity must be greater than zero.');
      expect(
        check(quantity: '-1').error,
        'Quantity must be greater than zero.',
      );
    });

    test('rejects more than 8 decimal places', () {
      expect(
        check(quantity: '0.123456789').error,
        'Quantity precision cannot exceed 8 decimal places.',
      );
    });

    test('limit orders require a price', () {
      expect(
        check(type: 'limit').error,
        'Limit price must be greater than zero for limit orders.',
      );
      expect(check(type: 'limit', limitPrice: '10').valid, isTrue);
    });

    test('stop-loss orders require a trigger price', () {
      expect(
        check(type: 'stop_loss').error,
        'Stop trigger price must be greater than zero for stop-loss orders.',
      );
      expect(check(type: 'stop_loss', stopPrice: '90').valid, isTrue);
    });

    test('sell rejects more than the available position', () {
      final result = check(side: 'sell', quantity: '2', positionQty: '1');
      expect(result.valid, isFalse);
      expect(result.error, contains('Insufficient virtual position'));
    });

    test('buy rejects more than available cash', () {
      final result = check(quantity: '20', cash: '1000', referencePrice: '100');
      expect(result.valid, isFalse);
      expect(result.error, contains('Insufficient virtual cash'));
    });
  });

  group('helpers', () {
    test('detectCandleGaps counts missing intervals', () {
      final candles = [
        CandleOut(
          t: DateTime.utc(2026, 1, 1, 0),
          o: Decimal.one,
          h: Decimal.one,
          l: Decimal.one,
          c: Decimal.one,
          v: Decimal.one,
        ),
        CandleOut(
          t: DateTime.utc(2026, 1, 1, 1),
          o: Decimal.one,
          h: Decimal.one,
          l: Decimal.one,
          c: Decimal.one,
          v: Decimal.one,
        ),
        CandleOut(
          t: DateTime.utc(2026, 1, 1, 4),
          o: Decimal.one,
          h: Decimal.one,
          l: Decimal.one,
          c: Decimal.one,
          v: Decimal.one,
        ),
      ];
      expect(detectCandleGaps(candles, '1h'), 1);
      expect(detectCandleGaps(candles, 'unknown'), 0);
    });

    test('isForecastExpired compares target time', () {
      final now = DateTime.utc(2026, 1, 1, 12);
      expect(isForecastExpired(DateTime.utc(2026, 1, 1, 11), now: now), isTrue);
      expect(
        isForecastExpired(DateTime.utc(2026, 1, 1, 13), now: now),
        isFalse,
      );
      expect(isForecastExpired(null), isFalse);
    });

    test('address and transaction hash validation', () {
      expect(
        isValidEthAddress('0x1234567890123456789012345678901234567890'),
        isTrue,
      );
      expect(isValidEthAddress('0x1234'), isFalse);
      expect(isValidEthAddress('1234'), isFalse);
      expect(isValidEthTxHash('0x${'a' * 64}'), isTrue);
      expect(isValidEthTxHash('0x${'a' * 63}'), isFalse);
    });

    test('shortenHash keeps head and tail', () {
      const hash = '0x1234567890abcdef1234567890abcdef12345678';
      expect(shortenHash(hash), '0x1234…5678');
      expect(shortenHash('0x123'), '0x123');
      expect(shortenHash(null), '-');
      expect(shortenHash(hash, head: 4, tail: 2), '0x12…78');
    });

    test('market and quote staleness use 10 s / 5 s thresholds', () {
      final now = DateTime.utc(2026, 1, 1, 12, 0, 10);
      expect(
        isMarketStale(DateTime.utc(2026, 1, 1, 12, 0, 0), now: now),
        isFalse,
      );
      expect(
        isMarketStale(DateTime.utc(2026, 1, 1, 11, 59, 50), now: now),
        isTrue,
      );
      expect(isMarketStale(null, now: now), isTrue);

      expect(
        isQuoteStale(DateTime.utc(2026, 1, 1, 12, 0, 5), now: now),
        isFalse,
      );
      expect(
        isQuoteStale(DateTime.utc(2026, 1, 1, 12, 0, 0), now: now),
        isTrue,
      );
    });
  });
}
