import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/trade/presentation/trade_screen.dart';
import 'package:quantachain/features/wallets/presentation/wallets_screen.dart';

class _SeededAuth extends AuthController {
  _SeededAuth(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

Widget _wrap(Widget child, AuthState auth) => ProviderScope(
  overrides: [
    backendGatewayProvider.overrideWithValue(MockBackendGateway()),
    authControllerProvider.overrideWith((_) => _SeededAuth(auth)),
  ],
  child: MaterialApp(theme: AppTheme.dark(), home: child),
);

AuthState _userAuth({String kycStatus = 'not_submitted'}) => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'u-1',
    email: 'user@quantachain.app',
    role: 'user',
    kycStatus: kycStatus,
    createdAt: DateTime.utc(2026),
  ),
);

void main() {
  group('Module 9: Trading & Order Execution — Functional Tests', () {
    testWidgets('TradeScreen renders paper simulation banner and order controls', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const TradeScreen(), _userAuth()));
      await tester.pumpAndSettle();

      expect(find.text('Spot Paper Trading'), findsOneWidget);
      expect(find.textContaining('BTC'), findsWidgets);
    });

    testWidgets('WalletsScreen renders balances, deposit copy, and KYC withdrawal gate', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const WalletsScreen(), _userAuth()));
      await tester.pumpAndSettle();

      expect(find.text('Wallet Balances'), findsOneWidget);
      await tester.tap(find.text('Deposit'));
      await tester.pumpAndSettle();
      expect(find.text('Copy Deposit Address'), findsOneWidget);

      await tester.tap(find.text('Withdraw'));
      await tester.pumpAndSettle();
      expect(find.text('KYC Verification Required'), findsOneWidget);
    });
  });
}
