import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/features/markets/domain/indicators.dart';

void main() {
  group('computeEma', () {
    test('returns all nulls when there are fewer samples than the period', () {
      expect(Indicators.computeEma([1, 2], 3), [null, null]);
    });

    test('non-positive period returns all nulls', () {
      expect(Indicators.computeEma([1, 2, 3], 0), [null, null, null]);
    });

    test('period 1 mirrors the input', () {
      expect(Indicators.computeEma([1, 2, 3], 1), [1.0, 2.0, 3.0]);
    });

    test('seeds with the SMA and then applies the smoothing factor', () {
      // period 3 → k = 0.5; seed = (1+2+3)/3 = 2; then 4*0.5+2*0.5 = 3;
      // 5*0.5+3*0.5 = 4.
      expect(Indicators.computeEma([1, 2, 3, 4, 5], 3), [
        null,
        null,
        2.0,
        3.0,
        4.0,
      ]);
    });

    test('handles an empty list', () {
      expect(Indicators.computeEma(const [], 5), isEmpty);
    });
  });

  group('computeSma', () {
    test('returns all nulls when there are fewer samples than the period', () {
      expect(Indicators.computeSma([1, 2], 3), [null, null]);
    });

    test('sliding window averages', () {
      expect(Indicators.computeSma([1, 2, 3, 4, 5], 3), [
        null,
        null,
        2.0,
        3.0,
        4.0,
      ]);
    });

    test('period 1 mirrors the input', () {
      expect(Indicators.computeSma([2, 4, 6], 1), [2.0, 4.0, 6.0]);
    });

    test('handles an empty list', () {
      expect(Indicators.computeSma(const [], 2), isEmpty);
    });
  });

  group('computeBollinger', () {
    test('constant series collapses upper and lower onto the mean', () {
      final bands = Indicators.computeBollinger(List.filled(5, 10), period: 3);
      expect(bands.upper.last, closeTo(10, 1e-9));
      expect(bands.lower.last, closeTo(10, 1e-9));
    });

    test('known window: [1,2] with period 2 and mult 1', () {
      final bands = Indicators.computeBollinger([1, 2], period: 2, mult: 1);
      // mean 1.5, population std 0.5.
      expect(bands.upper.last, closeTo(2.0, 1e-9));
      expect(bands.lower.last, closeTo(1.0, 1e-9));
    });

    test('short input returns all nulls', () {
      final bands = Indicators.computeBollinger([1], period: 5);
      expect(bands.upper, [null]);
      expect(bands.lower, [null]);
    });

    test('non-positive period returns all nulls', () {
      final bands = Indicators.computeBollinger([1, 2, 3], period: 0);
      expect(bands.upper, [null, null, null]);
      expect(bands.lower, [null, null, null]);
    });

    test('bands are aligned with the input length', () {
      final values = List.generate(30, (i) => i.toDouble());
      final bands = Indicators.computeBollinger(values, period: 20);
      expect(bands.upper, hasLength(30));
      expect(bands.lower, hasLength(30));
      expect(bands.upper.take(19), everyElement(isNull));
      expect(bands.upper[19], isNotNull);
    });
  });
}
