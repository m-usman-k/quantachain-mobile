import 'dart:math' as math;

/// Pure-Dart indicator math ported from the website's
/// `src/components/charts/CandlestickChart.tsx`.
///
/// These operate on chart values (doubles are the chart coordinate space);
/// the app's money/quantity DTOs remain `Decimal`.
class Indicators {
  const Indicators._();

  /// Exponential moving average, aligned with [values]:
  /// `null` until [period] samples exist.
  static List<double?> computeEma(List<double> values, int period) {
    final out = List<double?>.filled(values.length, null);
    if (values.length < period || period <= 0) return out;
    final k = 2 / (period + 1);
    var sum = 0.0;
    for (var i = 0; i < period; i++) {
      sum += values[i];
    }
    var ema = sum / period;
    out[period - 1] = ema;
    for (var i = period; i < values.length; i++) {
      ema = values[i] * k + ema * (1 - k);
      out[i] = ema;
    }
    return out;
  }

  /// Simple moving average, aligned with [values].
  static List<double?> computeSma(List<double> values, int period) {
    final out = List<double?>.filled(values.length, null);
    if (values.length < period || period <= 0) return out;
    var sum = 0.0;
    for (var i = 0; i < values.length; i++) {
      sum += values[i];
      if (i >= period) sum -= values[i - period];
      if (i >= period - 1) out[i] = sum / period;
    }
    return out;
  }

  /// Bollinger bands (upper and lower), aligned with [values].
  static ({List<double?> upper, List<double?> lower}) computeBollinger(
    List<double> values, {
    int period = 20,
    double mult = 2,
  }) {
    final upper = List<double?>.filled(values.length, null);
    final lower = List<double?>.filled(values.length, null);
    if (values.length < period || period <= 0) {
      return (upper: upper, lower: lower);
    }
    for (var i = period - 1; i < values.length; i++) {
      var sum = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        sum += values[j];
      }
      final mean = sum / period;
      var sq = 0.0;
      for (var j = i - period + 1; j <= i; j++) {
        final diff = values[j] - mean;
        sq += diff * diff;
      }
      final std = math.sqrt(sq / period);
      upper[i] = mean + mult * std;
      lower[i] = mean - mult * std;
    }
    return (upper: upper, lower: lower);
  }
}
