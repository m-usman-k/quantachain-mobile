import 'package:decimal/decimal.dart';

import '../backend/backend_gateway.dart';

/// Candle interval lengths in milliseconds (website `INTERVAL_MS`).
const Map<String, int> intervalMs = {
  '1m': 60000,
  '5m': 300000,
  '15m': 900000,
  '1h': 3600000,
  '4h': 14400000,
  '1d': 86400000,
};

/// Counts unrecovered gaps in a candle series.
int detectCandleGaps(List<CandleOut> candles, String interval) {
  final stepMs = intervalMs[interval];
  if (stepMs == null || candles.length < 2) return 0;
  var gaps = 0;
  for (var i = 1; i < candles.length; i++) {
    final delta = candles[i].t.difference(candles[i - 1].t).inMilliseconds;
    if (delta > stepMs * 1.5) gaps += 1;
  }
  return gaps;
}

bool isForecastExpired(DateTime? targetTime, {DateTime? now}) {
  if (targetTime == null) return false;
  return targetTime.toUtc().isBefore(now ?? DateTime.now().toUtc());
}

/// Inputs for the paper-order validation, mirroring the website.
class PaperOrderValidationInput {
  const PaperOrderValidationInput({
    required this.side,
    required this.type,
    required this.quantity,
    this.limitPrice,
    this.stopPrice,
    required this.availableCash,
    required this.availablePositionQty,
    this.referencePrice,
  });

  final String side; // buy | sell
  final String type; // market | limit | stop_loss
  final Decimal quantity;
  final Decimal? limitPrice;
  final Decimal? stopPrice;
  final Decimal availableCash;
  final Decimal availablePositionQty;
  final Decimal? referencePrice;
}

class PaperOrderValidation {
  const PaperOrderValidation({required this.valid, this.error});
  final bool valid;
  final String? error;
}

/// Port of the website's `validatePaperOrder`.
PaperOrderValidation validatePaperOrder(PaperOrderValidationInput input) {
  final quantity = input.quantity;
  if (quantity <= Decimal.zero) {
    return const PaperOrderValidation(
      valid: false,
      error: 'Quantity must be greater than zero.',
    );
  }

  final decimals = quantity.toString().split('.').elementAtOrNull(1);
  if (decimals != null && decimals.length > 8) {
    return const PaperOrderValidation(
      valid: false,
      error: 'Quantity precision cannot exceed 8 decimal places.',
    );
  }

  if (input.type == 'limit' &&
      (input.limitPrice == null || input.limitPrice! <= Decimal.zero)) {
    return const PaperOrderValidation(
      valid: false,
      error: 'Limit price must be greater than zero for limit orders.',
    );
  }

  if (input.type == 'stop_loss' &&
      (input.stopPrice == null || input.stopPrice! <= Decimal.zero)) {
    return const PaperOrderValidation(
      valid: false,
      error:
          'Stop trigger price must be greater than zero for stop-loss orders.',
    );
  }

  if (input.side == 'sell' && quantity > input.availablePositionQty) {
    return PaperOrderValidation(
      valid: false,
      error:
          'Insufficient virtual position: ${input.availablePositionQty} available to sell.',
    );
  }

  if (input.side == 'buy') {
    final estPrice = input.type == 'limit' && input.limitPrice != null
        ? input.limitPrice
        : input.referencePrice;
    if (estPrice != null &&
        estPrice > Decimal.zero &&
        quantity * estPrice > input.availableCash) {
      return PaperOrderValidation(
        valid: false,
        error:
            'Insufficient virtual cash balance (${input.availableCash.toStringAsFixed(2)} USD available).',
      );
    }
  }

  return const PaperOrderValidation(valid: true);
}

extension _ElementAtOrNull on List<String> {
  String? elementAtOrNull(int index) =>
      index >= 0 && index < length ? this[index] : null;
}
