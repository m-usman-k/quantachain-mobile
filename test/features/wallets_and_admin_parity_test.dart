import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/admin/presentation/admin_tests_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_withdrawals_screen.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/wallets/presentation/wallets_screen.dart';

class _SeededAuthController extends AuthController {
  _SeededAuthController(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

Widget _wrap(Widget child, {required AuthState authState}) => ProviderScope(
  overrides: [
    backendGatewayProvider.overrideWithValue(MockBackendGateway()),
    authControllerProvider.overrideWith((_) => _SeededAuthController(authState)),
  ],
  child: MaterialApp(theme: AppTheme.dark(), home: child),
);

AuthState _userAuth({String kycStatus = 'not_submitted'}) => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'user-1',
    email: 'user@quantachain.app',
    fullName: 'Test User',
    role: 'user',
    kycStatus: kycStatus,
    createdAt: DateTime.utc(2026),
  ),
);

AuthState _adminAuth() => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'admin-1',
    email: 'admin@quantachain.app',
    fullName: 'Admin User',
    role: 'admin',
    kycStatus: 'approved',
    createdAt: DateTime.utc(2026),
  ),
);

void main() {
  testWidgets('WalletsScreen shows balances, deposit address, and KYC gate', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const WalletsScreen(), authState: _userAuth()));
    await tester.pumpAndSettle();

    expect(find.text('Wallet Balances'), findsOneWidget);
    expect(find.textContaining('TRON (TRC20)'), findsWidgets);

    await tester.tap(find.text('Deposit'));
    await tester.pumpAndSettle();
    expect(find.text('USDT Deposit Address'), findsOneWidget);
    expect(find.text('Copy Deposit Address'), findsOneWidget);

    await tester.tap(find.text('Withdraw'));
    await tester.pumpAndSettle();
    expect(find.text('KYC Verification Required'), findsOneWidget);
  });

  testWidgets('AdminWithdrawalsScreen renders hot wallets and pending queue', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const AdminWithdrawalsScreen(), authState: _adminAuth()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hot Wallets'), findsOneWidget);
    expect(find.text('Withdrawal Queue'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
  });

  testWidgets('AdminTestsScreen renders catalog and runs full suite', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const AdminTestsScreen(), authState: _adminAuth()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test Catalog'), findsOneWidget);
    expect(find.text('Run Full Suite'), findsOneWidget);

    await tester.tap(find.text('Run Full Suite'));
    await tester.pumpAndSettle();

    expect(find.textContaining('18/18 passed'), findsWidgets);
  });
}
