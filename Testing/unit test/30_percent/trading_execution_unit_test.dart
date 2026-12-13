import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/utils/validators.dart';

void main() {
  group('Module 9: Trading & Order Execution — Unit Tests', () {
    test('validatePaperOrder rejects non-positive and over-precise qty', () {
      final zeroQty = validatePaperOrder(
        PaperOrderValidationInput(
          side: 'buy',
          type: 'market',
          quantity: Decimal.zero,
          availableCash: Decimal.fromInt(10000),
          availablePositionQty: Decimal.zero,
          referencePrice: Decimal.fromInt(90000),
        ),
      );
      expect(zeroQty.valid, isFalse);

      final tooManyDecimals = validatePaperOrder(
        PaperOrderValidationInput(
          side: 'buy',
          type: 'market',
          quantity: Decimal.parse('0.123456789'),
          availableCash: Decimal.fromInt(100000),
          availablePositionQty: Decimal.zero,
          referencePrice: Decimal.fromInt(90000),
        ),
      );
      expect(tooManyDecimals.valid, isFalse);
    });

    test('validatePaperOrder enforces cash and position balance limits', () {
      final insufficientCash = validatePaperOrder(
        PaperOrderValidationInput(
          side: 'buy',
          type: 'market',
          quantity: Decimal.fromInt(2),
          availableCash: Decimal.fromInt(10000),
          availablePositionQty: Decimal.zero,
          referencePrice: Decimal.fromInt(90000),
        ),
      );
      expect(insufficientCash.valid, isFalse);

      final insufficientPos = validatePaperOrder(
        PaperOrderValidationInput(
          side: 'sell',
          type: 'market',
          quantity: Decimal.fromInt(1),
          availableCash: Decimal.fromInt(10000),
          availablePositionQty: Decimal.parse('0.25'),
          referencePrice: Decimal.fromInt(90000),
        ),
      );
      expect(insufficientPos.valid, isFalse);

      final validLimit = validatePaperOrder(
        PaperOrderValidationInput(
          side: 'buy',
          type: 'limit',
          quantity: Decimal.parse('0.1'),
          limitPrice: Decimal.fromInt(85000),
          availableCash: Decimal.fromInt(10000),
          availablePositionQty: Decimal.zero,
          referencePrice: Decimal.fromInt(90000),
        ),
      );
      expect(validLimit.valid, isTrue);
    });

    test('OrderCreateInput and TradingCapabilities serialize/parse mode', () {
      final order = OrderCreateInput(
        symbol: 'BTC',
        side: 'buy',
        type: 'limit',
        quantity: Decimal.parse('0.05'),
        price: Decimal.fromInt(88000),
        mode: 'live',
        clientOrderId: 'qc_live_001',
      );
      final json = order.toJson();
      expect(json['mode'], 'live');
      expect(json['client_order_id'], 'qc_live_001');
      expect(json['price'], 88000.0);

      final caps = TradingCapabilities.fromJson(const {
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
      expect(caps.liveEnabled, isTrue);
      expect(caps.kycRequiredForLive, isTrue);
      expect(caps.walletEnabled, isTrue);
    });

    test('WalletOut and WithdrawalOut parse Decimal balances', () {
      final wallet = WalletOut.fromJson(const {
        'chain': 'tron',
        'chain_name': 'TRON (TRC20)',
        'asset': 'USDT',
        'available': '1500.25',
        'locked': '100.00',
        'total': '1600.25',
      });
      expect(wallet.available, Decimal.parse('1500.25'));
      expect(wallet.total, Decimal.parse('1600.25'));

      final wd = WithdrawalOut.fromJson(const {
        'id': 'wd-1',
        'user_id': 'u-1',
        'chain': 'tron',
        'asset': 'USDT',
        'amount': '100',
        'fee': '1',
        'net_amount': '99',
        'to_address': 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        'status': 'pending',
        'created_at': '2026-12-13T10:00:00Z',
      });
      expect(wd.netAmount, Decimal.fromInt(99));
      expect(wd.status, 'pending');
    });
  });
}
