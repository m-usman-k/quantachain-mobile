import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

class _AdminAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path.replaceFirst('/api/v1', '');
    if (path == '/admin/overview') {
      return _json(200, {
        'sources_connected': 5,
        'sources_total': 6,
        'events_per_minute': 20,
        'registered_users': 40,
        'active_users_24h': 12,
        'open_alerts_24h': 1,
        'generated_at': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/admin/audit-logs/verify') {
      return _json(200, {'valid': true, 'checked': 55});
    }
    if (path == '/wallets/admin/hot-wallets') {
      return _json(200, [
        {
          'chain': 'tron',
          'chain_name': 'TRON (TRC20)',
          'asset': 'USDT',
          'address': 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
          'balance': 20000,
          'min_balance': 5000,
          'low': false,
        },
      ]);
    }
    if (path == '/wallets/admin/withdrawals') {
      return _json(200, {
        'items': [
          {
            'id': 'wd-1',
            'user_id': 'u-1',
            'chain': 'tron',
            'asset': 'USDT',
            'amount': 100,
            'fee': 1,
            'net_amount': 99,
            'to_address': 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
            'status': 'pending',
            'created_at': '2026-12-13T10:00:00Z',
          },
        ],
        'total': 1,
        'limit': 50,
        'offset': 0,
      });
    }
    if (path == '/wallets/admin/withdrawals/wd-1/decision') {
      return _json(200, {
        'id': 'wd-1',
        'user_id': 'u-1',
        'chain': 'tron',
        'asset': 'USDT',
        'amount': 100,
        'fee': 1,
        'net_amount': 99,
        'to_address': 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        'status': 'approved',
        'created_at': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/admin/tests/catalog') {
      return _json(200, {
        'total_tests': 18,
        'modules': [
          {'module': 'tests/test_auth_module.py', 'count': 8, 'tests': []},
        ],
        'feature_mapping': [],
      });
    }
    if (path == '/admin/tests/run') {
      return _json(200, {
        'id': 'run-1',
        'scope': 'full',
        'status': 'passed',
        'triggered_by': 'admin@quantachain.app',
        'triggered_at': '2026-12-13T10:00:00Z',
        'total': 18,
        'passed': 18,
        'failed': 0,
        'skipped': 0,
        'errors': 0,
        'cases': [],
        'raw_output': '18 passed',
      });
    }
    return _json(404, {'detail': 'unmocked $path'});
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object? body) => ResponseBody.fromString(
  jsonEncode(body),
  status,
  headers: const {
    'content-type': ['application/json'],
  },
);

void main() {
  group('Module 7: Admin Dashboard & Monitoring — Integration Tests', () {
    test('HttpBackendGateway executes overview, audit verify, withdrawals & test runner', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = _AdminAdapter();
      final gw = HttpBackendGateway(
        dio: dio,
        refreshDio: dio,
      );
      gw.setTokens(const TokenPair(accessToken: 'admin', refreshToken: 'ref'));

      final overview = (await gw.getAdminOverview()).valueOrNull!;
      expect(overview.registeredUsers, 40);

      final verify = (await gw.verifyAuditChain()).valueOrNull!;
      expect(verify.valid, isTrue);

      final hot = (await gw.getAdminHotWallets()).valueOrNull!;
      expect(hot.single.chain, 'tron');

      final queue = (await gw.getAdminWithdrawals()).valueOrNull!;
      expect(queue.items.single.status, 'pending');

      final decided = (await gw.decideWithdrawal('wd-1', approve: true)).valueOrNull!;
      expect(decided.status, 'approved');

      final catalog = (await gw.getTestsCatalog()).valueOrNull!;
      expect(catalog.totalTests, 18);

      final run = (await gw.runAdminTests(scope: 'full')).valueOrNull!;
      expect(run.passed, 18);
      gw.dispose();
    });
  });
}
