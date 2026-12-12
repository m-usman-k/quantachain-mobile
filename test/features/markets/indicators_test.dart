import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/features/markets/domain/indicators.dart';

void main() {
  group('Indicators', () {
    test('EMA(3) matches the hand-calculated values', () {
      final ema = Indicators.computeEma([1, 2, 3, 4, 5], 3);
      expect(ema[0], isNull);
      expect(ema[1], isNull);
      expect(ema[2], closeTo(2.0, 1e-9));
      expect(ema[3], closeTo(3.0, 1e-9));
      expect(ema[4], closeTo(4.0, 1e-9));
    });

    test('EMA(9) and EMA(21) on a fixed 60-candle list', () {
      final closes = List.generate(60, (i) => 100 + i * 1.5);
      final ema9 = Indicators.computeEma(closes, 9);
      final ema21 = Indicators.computeEma(closes, 21);

      expect(ema9.sublist(0, 8).every((v) => v == null), isTrue);
      expect(ema9[8], closeTo(_mean(closes.sublist(0, 9)), 1e-9));
      final k9 = 2 / 10;
      expect(ema9[9], closeTo(closes[9] * k9 + ema9[8]! * (1 - k9), 1e-9));

      expect(ema21.sublist(0, 20).every((v) => v == null), isTrue);
      expect(ema21[20], closeTo(_mean(closes.sublist(0, 21)), 1e-9));
      final k21 = 2 / 22;
      expect(
        ema21[21],
        closeTo(closes[21] * k21 + ema21[20]! * (1 - k21), 1e-9),
      );
    });

    test('SMA(50) on a fixed 60-candle list', () {
      final closes = List.generate(60, (i) => 100 + i * 1.5);
      final sma = Indicators.computeSma(closes, 50);
      expect(sma.sublist(0, 49).every((v) => v == null), isTrue);
      expect(sma[49], closeTo(_mean(closes.sublist(0, 50)), 1e-9));
      expect(sma[59], closeTo(_mean(closes.sublist(10, 60)), 1e-9));
    });

    test('Bollinger(20, 2) on a fixed 60-candle list', () {
      final closes = List.generate(60, (i) => 100 + i * 1.5);
      final boll = Indicators.computeBollinger(closes);
      expect(boll.upper.sublist(0, 19).every((v) => v == null), isTrue);
      final window = closes.sublist(0, 20);
      final mean = _mean(window);
      final std = _std(window, mean);
      expect(boll.upper[19], closeTo(mean + 2 * std, 1e-9));
      expect(boll.lower[19], closeTo(mean - 2 * std, 1e-9));
    });

    test('fewer candles than the period gives an empty list', () {
      final closes = [1.0, 2.0, 3.0];
      expect(Indicators.computeEma(closes, 9).every((v) => v == null), isTrue);
      expect(Indicators.computeSma(closes, 50).every((v) => v == null), isTrue);
      final boll = Indicators.computeBollinger(closes);
      expect(boll.upper.every((v) => v == null), isTrue);
      expect(boll.lower.every((v) => v == null), isTrue);
    });
  });
}

double _mean(List<double> values) =>
    values.reduce((a, b) => a + b) / values.length;

double _std(List<double> values, double mean) {
  final sq = values.fold<double>(0, (sum, v) => sum + (v - mean) * (v - mean));
  return math.sqrt(sq / values.length);
}
