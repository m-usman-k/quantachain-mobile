import 'package:decimal/decimal.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  group('Automated Regression Suite — 30% Implementation (M1, M2, M7, M9)', () {
    test('ATC-01: Auth, KYC submission & session lifecycle', () async {
      final gw = MockBackendGateway();
      final login = (await gw.login(
        email: 'researcher@quantachain.local',
        password: 'Password123!',
      )).valueOrNull!;
      expect(login.tokens?.accessToken, isNotEmpty);

      final kyc = (await gw.submitKyc(
        const KycSubmitInput(
          legalFullName: 'Demo Researcher',
          dateOfBirth: '1998-04-12',
          nationality: 'PK',
          countryOfResidence: 'PK',
          addressLine: '123 Quanta Street',
          city: 'Islamabad',
          postalCode: '44000',
          idType: 'passport',
          idNumber: 'AB1234567',
          idFrontData: 'data:text/plain;base64,front_payload',
          selfieData: 'data:text/plain;base64,selfie_payload',
          sourceOfFunds: 'Salary',
        ),
      )).valueOrNull!;
      expect(kyc.status, 'pending');
    });

    test('ATC-02: Multi-Source Market Aggregation overview, candles & indicators', () async {
      final gw = MockBackendGateway();
      final overview = (await gw.getMarketOverview()).valueOrNull!;
      expect(overview.assets, isNotEmpty);

      final candles = (await gw.getMarketCandles('BTC')).valueOrNull!;
      expect(candles, isNotEmpty);

      final indicators = (await gw.getMarketIndicators('BTC')).valueOrNull!;
      expect(indicators.symbol, 'BTC');
    });

    test('ATC-03: Admin Monitoring, KYC review, Withdrawals & Test Runner', () async {
      final gw = MockBackendGateway();
      final overview = (await gw.getAdminOverview()).valueOrNull!;
      expect(overview.registeredUsers, greaterThan(0));

      final reviewed = (await gw.reviewKyc(
        'kyc-1',
        decision: 'approved',
        reviewNotes: 'Verified',
      )).valueOrNull!;
      expect(reviewed.status, 'approved');

      final catalog = (await gw.getTestsCatalog()).valueOrNull!;
      expect(catalog.totalTests, 18);

      final run = (await gw.runAdminTests(scope: 'full')).valueOrNull!;
      expect(run.status, 'passed');
    });

    test('ATC-04: Paper Trading execution, reset & Wallets withdrawal lifecycle', () async {
      final gw = MockBackendGateway();
      final order = (await gw.placeOrder(
        OrderCreateInput(
          symbol: 'BTC',
          side: 'buy',
          type: 'market',
          quantity: Decimal.parse('0.05'),
          clientOrderId: 'qc_atc_001',
        ),
      )).valueOrNull!;
      expect(order.status, 'filled');

      final reset = (await gw.resetPaperAccount()).valueOrNull!;
      expect(reset.portfolio.cash, greaterThan(Decimal.zero));

      final wd = (await gw.requestWithdrawal(
        chain: 'tron',
        asset: 'USDT',
        amount: Decimal.fromInt(50),
        toAddress: 'T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb',
        clientWithdrawalId: 'qc_atc_wd_001',
      )).valueOrNull!;
      expect(wd.status, 'pending');

      final cancelled = (await gw.cancelWithdrawal(wd.id)).valueOrNull!;
      expect(cancelled.status, 'cancelled');
    });
  });
}
