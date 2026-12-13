import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

class _TradingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path.replaceFirst('/api/v1', '');
    if (path == '/trading/mode') {
      return _json(200, {
        'paper': true,
        'live_enabled': true,
        'kyc_required_for_live': true,
        'wallet_enabled': true,
        'quote_asset': 'USDT',
        'paper_starting_balance': 100000,
        'paper_fee_rate': 0.001,
        'paper_slippage_bps': 5,
        'order_types': ['market', 'limit'],
      });
    }
    if (path == '/trading/portfolio') {
      return _json(200, {
        'mode': options.queryParameters['mode'] ?? 'paper',
        'quote_asset': 'USDT',
        'cash': 100000,
        'positions_value': 0,
        'equity': 100000,
        'unrealized_pnl': 0,
        'realized_pnl': 0,
        'fees_paid': 0,
        'positions': [],
        'allocation': [],
        'updated_at': '2026-12-13T10:00:00Z',
      });
    }
    if (options.method == 'POST' && path == '/trading/orders') {
      return _json(201, {
        'id': 'ord-1',
        'mode': 'paper',
        'exchange': 'paper',
        'symbol': 'BTC',
        'pair': 'BTCUSDT',
        'side': 'buy',
        'type': 'market',
        'quantity': 0.1,
        'status': 'filled',
        'filled_quantity': 0.1,
        'remaining_quantity': 0,
        'avg_fill_price': 95000,
        'fee': 9.5,
        'fee_asset': 'USDT',
        'client_order_id': 'qc_ord_001',
        'created_at': '2026-12-13T10:00:00Z',
      });
    }
    if (path == '/wallets') {
      return _json(200, [
        {
          'chain': 'tron',
          'chain_name': 'TRON (TRC20)',
          'asset': 'USDT',
          'available': 2000,
          'locked': 0,
          'total': 2000,
        },
      ]);
    }
    if (path == '/wallets/tron/address') {
      return _json(200, {
        'chain': 'tron',
        'chain_name': 'TRON (TRC20)',
        'kind': 'tron',
        'address': 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE',
        'native_symbol': 'TRX',
        'explorer': 'https://tronscan.org',
        'assets': [],
      });
    }
    if (options.method == 'POST' && path == '/wallets/withdrawals') {
      return _json(201, {
        'id': 'wd-9',
        'user_id': 'u-1',
        'chain': 'tron',
        'asset': 'USDT',
        'amount': 50,
        'fee': 1,
        'net_amount': 49,
        'to_address': 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        'status': 'pending',
        'created_at': '2026-12-13T10:00:00Z',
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
  group('Module 9: Trading & Wallets — Integration Tests', () {
    test('HttpBackendGateway executes trading mode, portfolio, order & wallet flows', () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = _TradingAdapter();
      final gw = HttpBackendGateway(
        dio: dio,
        refreshDio: dio,
      );
      gw.setTokens(const TokenPair(accessToken: 'tok', refreshToken: 'ref'));

      final mode = (await gw.getTradingMode()).valueOrNull!;
      expect(mode.liveEnabled, isTrue);
      expect(mode.walletEnabled, isTrue);

      final portfolio = (await gw.getPortfolio(mode: 'live')).valueOrNull!;
      expect(portfolio.mode, 'live');

      final order = (await gw.placeOrder(
        OrderCreateInput(
          symbol: 'BTC',
          side: 'buy',
          type: 'market',
          quantity: Decimal.parse('0.1'),
          clientOrderId: 'qc_ord_001',
        ),
      )).valueOrNull!;
      expect(order.status, 'filled');

      final wallets = (await gw.getWallets()).valueOrNull!;
      expect(wallets.single.available, Decimal.fromInt(2000));

      final addr = (await gw.getDepositAddress('tron')).valueOrNull!;
      expect(addr.address, 'TQn9Y2khEsLJW1ChVWFMSMeRDow5KcbLSE');

      final wd = (await gw.requestWithdrawal(
        chain: 'tron',
        asset: 'USDT',
        amount: Decimal.fromInt(50),
        toAddress: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        clientWithdrawalId: 'qc_wd_001',
      )).valueOrNull!;
      expect(wd.status, 'pending');
      gw.dispose();
    });
  });
}
