import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  group('Module 7: Admin Dashboard & System Monitoring — Unit Tests', () {
    test('AdminOverviewOut and SystemMetricsOut parse telemetry fields', () {
      final overview = AdminOverviewOut.fromJson(const {
        'sources_connected': 5,
        'sources_total': 6,
        'events_per_minute': '24.5',
        'uptime_pct_24h': '99.95',
        'registered_users': 142,
        'active_users_24h': 38,
        'open_alerts_24h': 3,
        'generated_at': '2026-12-13T10:00:00Z',
      });
      expect(overview.sourcesConnected, 5);
      expect(overview.registeredUsers, 142);

      final metrics = SystemMetricsOut.fromJson(const {
        'host': 'qc-prod-1',
        'pid': 1024,
        'cpu_percent': '18.4',
        'cpu_count': 4,
        'memory': {'percent': 42.1},
        'disk': {'percent': 31.0},
        'process': {'rss_mb': 210},
        'python': '3.12.2',
        'platform': 'Linux',
        'sampled_at': '2026-12-13T10:00:00Z',
      });
      expect(metrics.host, 'qc-prod-1');
      expect(metrics.cpuCount, 4);
      expect(metrics.cpuPercent, Decimal.parse('18.4'));
    });

    test('AdminJobOut and HotWalletOut parse state flags', () {
      final job = AdminJobOut.fromJson(const {
        'name': 'market_ingestion',
        'module': 'M2',
        'interval_seconds': 60,
        'enabled': true,
        'paused': false,
        'running': true,
        'run_count': 500,
        'error_count': 1,
      });
      expect(job.name, 'market_ingestion');
      expect(job.running, isTrue);

      final hw = HotWalletOut.fromJson(const {
        'chain': 'tron',
        'chain_name': 'TRON (TRC20)',
        'asset': 'USDT',
        'address': 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
        'balance': '15000',
        'min_balance': '5000',
        'low': false,
      });
      expect(hw.low, isFalse);
      expect(hw.balance, Decimal.fromInt(15000));
    });

    test('DatasetCollectionInfo and TestCatalogOut parse catalog metadata', () {
      final col = DatasetCollectionInfo.fromJson(const {
        'name': 'market_ticks',
        'count': 2500,
        'is_timeseries': true,
        'sample_fields': ['symbol', 'price', 'ts'],
      });
      expect(col.isTimeseries, isTrue);
      expect(col.sampleFields, ['symbol', 'price', 'ts']);

      final catalog = TestCatalogOut.fromJson(const {
        'total_tests': 18,
        'modules': [
          {
            'module': 'tests/test_auth_module.py',
            'count': 8,
            'tests': ['test_login'],
          },
        ],
        'feature_mapping': [
          {
            'feature': 'Auth',
            'modules': ['tests/test_auth_module.py'],
            'covered': true,
            'test_count': 8,
          },
        ],
      });
      expect(catalog.totalTests, 18);
      expect(catalog.modules.single.count, 8);
      expect(catalog.featureMapping.single.covered, isTrue);
    });
  });
}
