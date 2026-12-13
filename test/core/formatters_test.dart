import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/utils/formatters.dart';

void main() {
  group('formatCurrency', () {
    test('null returns dash', () {
      expect(formatCurrency(null), '-');
    });

    test('formats USD with two decimals and thousands separators', () {
      expect(formatCurrency(Decimal.parse('1234.5')), r'$1,234.50');
    });

    test('zero uses two decimals', () {
      expect(formatCurrency(Decimal.zero), r'$0.00');
    });

    test('sub-one values use six decimals', () {
      expect(formatCurrency(Decimal.parse('0.123456')), r'$0.123456');
    });

    test('negative values keep the sign', () {
      expect(formatCurrency(Decimal.parse('-12.345')), r'-$12.35');
    });

    test('non-USD currency uses the code as prefix', () {
      expect(formatCurrency(Decimal.parse('1.5'), currency: 'PKR'), 'PKR 1.50');
    });

    test('honours a custom decimal count for values >= 1', () {
      expect(formatCurrency(Decimal.parse('2.5'), decimals: 4), r'$2.5000');
    });
  });

  group('formatNumber', () {
    test('null returns dash', () {
      expect(formatNumber(null), '-');
    });

    test('groups thousands and rounds', () {
      expect(formatNumber(Decimal.parse('1234.5678')), '1,234.57');
    });

    test('zero decimals rounds to integer', () {
      expect(formatNumber(Decimal.parse('1234.5678'), decimals: 0), '1,235');
    });
  });

  group('formatCompact / formatUsdCompact', () {
    test('null returns dash', () {
      expect(formatCompact(null), '-');
      expect(formatUsdCompact(null), '-');
    });

    test('compacts large numbers', () {
      expect(formatCompact(Decimal.parse('1500000')), contains('M'));
      expect(formatCompact(Decimal.parse('2350000000000')), contains('T'));
    });

    test('usd compact prefixes a dollar sign', () {
      expect(formatUsdCompact(Decimal.parse('1500000')), startsWith(r'$'));
    });
  });

  group('formatPercent', () {
    test('null returns dash', () {
      expect(formatPercent(null), '-');
    });

    test('positive values get a plus sign', () {
      expect(formatPercent(Decimal.parse('12.345')), '+12.35%');
    });

    test('negative values keep the minus sign', () {
      expect(formatPercent(Decimal.parse('-5')), '-5.00%');
    });

    test('zero has no sign', () {
      expect(formatPercent(Decimal.zero), '0.00%');
    });

    test('honours a custom decimal count', () {
      expect(formatPercent(Decimal.parse('1.2345'), decimals: 1), '+1.2%');
    });
  });

  group('UTC date formatters', () {
    final iso = DateTime.parse('2026-01-02T03:04:05Z');

    test('null returns dash', () {
      expect(formatUtcDate(null), '-');
      expect(formatUtcShort(null), '-');
      expect(formatUtcDateTimeShort(null), '-');
    });

    test('formatUtcDate renders full UTC date', () {
      expect(formatUtcDate(iso), '02 Jan 2026, 03:04:05 UTC');
    });

    test('non-UTC input is converted to UTC', () {
      final local = DateTime.parse('2026-01-02T03:04:05Z').toLocal();
      expect(formatUtcDate(local), '02 Jan 2026, 03:04:05 UTC');
    });

    test('formatUtcShort renders time only', () {
      expect(formatUtcShort(iso), '03:04:05 UTC');
    });

    test('formatUtcDateTimeShort renders day, month and time', () {
      expect(formatUtcDateTimeShort(iso), '02 Jan 03:04 UTC');
    });
  });

  group('formatAgeSeconds', () {
    final now = DateTime.utc(2026, 1, 1, 12, 0, 0);

    test('null returns null', () {
      expect(formatAgeSeconds(null, now: now), isNull);
    });

    test('past timestamps return elapsed seconds', () {
      expect(
        formatAgeSeconds(now.subtract(const Duration(seconds: 90)), now: now),
        90,
      );
    });

    test('future timestamps clamp to zero', () {
      expect(
        formatAgeSeconds(now.add(const Duration(seconds: 5)), now: now),
        0,
      );
    });
  });

  group('staleness', () {
    final now = DateTime.utc(2026, 1, 1, 12, 0, 0);

    test('null is stale', () {
      expect(isMarketStale(null, now: now), isTrue);
      expect(isQuoteStale(null, now: now), isTrue);
    });

    test('market is fresh up to 10 s and stale after', () {
      expect(
        isMarketStale(
          now.subtract(Duration(seconds: BackendConfig.staleMarketSeconds)),
          now: now,
        ),
        isFalse,
      );
      expect(
        isMarketStale(
          now.subtract(
            Duration(seconds: BackendConfig.staleMarketSeconds + 1),
          ),
          now: now,
        ),
        isTrue,
      );
    });

    test('quote is fresh up to 5 s and stale after', () {
      expect(
        isQuoteStale(
          now.subtract(Duration(seconds: BackendConfig.staleQuoteSeconds)),
          now: now,
        ),
        isFalse,
      );
      expect(
        isQuoteStale(
          now.subtract(Duration(seconds: BackendConfig.staleQuoteSeconds + 1)),
          now: now,
        ),
        isTrue,
      );
    });
  });

  group('isValidEthAddress', () {
    final valid = '0x${'aB' * 20}';

    test('accepts 0x + 40 hex chars (mixed case)', () {
      expect(isValidEthAddress(valid), isTrue);
    });

    test('trims surrounding whitespace', () {
      expect(isValidEthAddress('  $valid  '), isTrue);
    });

    test('rejects wrong length', () {
      expect(isValidEthAddress('0x${'a' * 39}'), isFalse);
      expect(isValidEthAddress('0x${'a' * 41}'), isFalse);
    });

    test('rejects non-hex characters and missing prefix', () {
      expect(isValidEthAddress('0x${'g' * 40}'), isFalse);
      expect(isValidEthAddress('a' * 40), isFalse);
      expect(isValidEthAddress(''), isFalse);
    });
  });

  group('isValidEthTxHash', () {
    final valid = '0x${'1f' * 32}';

    test('accepts 0x + 64 hex chars', () {
      expect(isValidEthTxHash(valid), isTrue);
    });

    test('rejects address-length input', () {
      expect(isValidEthTxHash('0x${'a' * 40}'), isFalse);
    });

    test('rejects non-hex and empty input', () {
      expect(isValidEthTxHash('0x${'z' * 64}'), isFalse);
      expect(isValidEthTxHash(''), isFalse);
    });
  });

  group('shortenHash', () {
    test('null or empty returns dash', () {
      expect(shortenHash(null), '-');
      expect(shortenHash(''), '-');
    });

    test('short values are returned unchanged', () {
      expect(shortenHash('0xabc'), '0xabc');
    });

    test('long values keep head and tail', () {
      const hash = '0x1234567890abcdef1234567890abcdef12345678';
      expect(shortenHash(hash), '0x1234…5678');
    });

    test('custom head and tail', () {
      const hash = '0x1234567890abcdef';
      expect(shortenHash(hash, head: 4, tail: 2), '0x12…ef');
    });
  });

  group('cleanSourceName', () {
    test('null/blank falls back to News', () {
      expect(cleanSourceName(null), 'News');
      expect(cleanSourceName('   '), 'News');
    });

    test('plain names pass through', () {
      expect(cleanSourceName('CoinDesk'), 'CoinDesk');
    });

    test('splits on colon', () {
      expect(cleanSourceName('CoinDesk: Markets'), 'CoinDesk');
    });

    test('splits on pipe', () {
      expect(cleanSourceName('Reuters | Crypto'), 'Reuters');
    });

    test('splits on en dash, em dash and hyphen', () {
      expect(cleanSourceName('Bloomberg \u2013 Crypto'), 'Bloomberg');
      expect(cleanSourceName('The Block \u2014 News'), 'The Block');
      expect(cleanSourceName('Decrypt - Web3'), 'Decrypt');
    });

    test('truncates long names to 22 chars plus ellipsis', () {
      final out = cleanSourceName('A Very Long News Source Name Indeed');
      expect(out.endsWith('…'), isTrue);
      expect(out.length, lessThanOrEqualTo(23));
    });
  });
}
