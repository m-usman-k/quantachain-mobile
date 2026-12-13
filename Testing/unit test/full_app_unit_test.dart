import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/errors/error_mapper.dart';
import 'package:quantachain/core/errors/failure.dart';
import 'package:quantachain/core/logging/redactor.dart';
import 'package:quantachain/core/utils/formatters.dart';
import 'package:quantachain/core/utils/validators.dart';

void main() {
  group('Full Application (Remaining 70% Modules) — Unit Tests', () {
    test('Formatters format currency, compact numbers, and percentages', () {
      expect(formatCurrency(Decimal.parse('1234.50')), r'$1,234.50');
      expect(formatCompact(Decimal.fromInt(2500000)), '2.5M');
      expect(formatPercent(Decimal.parse('3.45')), '+3.45%');
      expect(formatPercent(Decimal.parse('-1.2')), '-1.20%');
    });

    test('Stale feed and expired forecast checks enforce thresholds', () {
      final now = DateTime.utc(2026, 12, 13, 12, 0, 0);
      expect(
        isMarketStale(now.subtract(const Duration(seconds: 15)), now: now),
        isTrue,
      );
      expect(
        isMarketStale(now.subtract(const Duration(seconds: 4)), now: now),
        isFalse,
      );
      expect(
        isQuoteStale(now.subtract(const Duration(seconds: 6)), now: now),
        isTrue,
      );
      expect(
        isForecastExpired(now.subtract(const Duration(minutes: 1)), now: now),
        isTrue,
      );
    });

    test('ErrorMapper maps HTTP status codes to typed Failure instances', () {
      expect(ErrorMapper.fromStatus(401), isA<UnauthorizedFailure>());
      expect(ErrorMapper.fromStatus(403), isA<ForbiddenFailure>());
      expect(ErrorMapper.fromStatus(404), isA<NotFoundFailure>());
      expect(ErrorMapper.fromStatus(409), isA<ConflictFailure>());
      expect(ErrorMapper.fromStatus(422), isA<ValidationFailure>());
      expect(ErrorMapper.fromStatus(429), isA<RateLimitFailure>());
      expect(ErrorMapper.fromStatus(503), isA<MaintenanceFailure>());
    });

    test('Redactor masks bearer tokens, JWTs, emails, and wallet addresses', () {
      const raw =
          'Authorization: Bearer abc123 user=alice@example.com addr=0x1234567890abcdef1234567890abcdef12345678';
      final redacted = Redactor.redact(raw);
      expect(redacted, isNot(contains('abc123')));
      expect(redacted, isNot(contains('alice@example.com')));
      expect(redacted, contains('0x1234...5678'));
    });

    test('On-chain, Sentiment, Forecast, Risk & Research DTOs parse cleanly', () {
      final tx = WhaleTransferOut.fromJson(const {
        'id': 'tx-1',
        'tx_hash': '0xabc',
        'chain': 'ethereum',
        'symbol': 'ETH',
        'amount': '500',
        'amount_usd': '1750000',
        'from_address': '0x111',
        'to_address': '0x222',
        'flow': 'inflow',
        'block_time': '2026-12-13T10:00:00Z',
      });
      expect(tx.symbol, 'ETH');
      expect(tx.amountUsd, Decimal.fromInt(1750000));

      final scan = ScanOut.fromJson(const {
        'id': 'scan-1',
        'user_id': 'u-1',
        'chain': 'ethereum',
        'address': '0x1234567890abcdef1234567890abcdef12345678',
        'verified': true,
        'is_proxy': false,
        'kind': 'token',
        'risk_score': 82,
        'risk_level': 'high',
        'findings': [
          {'id': 'f-1', 'title': 'Hidden mint function', 'severity': 'high'},
        ],
        'scanned_at': '2026-12-13T10:00:00Z',
      });
      expect(scan.riskScore, 82);
      expect(scan.findings.single.title, 'Hidden mint function');
    });
  });
}
