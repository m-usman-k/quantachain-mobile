import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/admin/presentation/admin_audit_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_health_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_sources_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_tests_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_users_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_withdrawals_screen.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';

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

AuthState _userAuth() => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'u-1',
    email: 'user@quantachain.app',
    role: 'user',
    createdAt: DateTime.utc(2026),
  ),
);

AuthState _adminAuth() => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'admin-1',
    email: 'admin@quantachain.app',
    role: 'admin',
    kycStatus: 'approved',
    createdAt: DateTime.utc(2026),
  ),
);

void main() {
  group('Module 7: Admin Dashboard & Monitoring — Functional Tests', () {
    testWidgets('AdminShell blocks non-admin users with RBAC guard', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const AdminHealthScreen(), _userAuth()));
      await tester.pumpAndSettle();
      expect(find.text('Administrator Access Required'), findsOneWidget);
    });

    testWidgets('AdminHealth, Sources, Users, Audit, Withdrawals & Tests render for admin', (
      tester,
    ) async {
      for (final screen in const [
        AdminHealthScreen(),
        AdminSourcesScreen(),
        AdminUsersScreen(),
        AdminAuditScreen(),
        AdminWithdrawalsScreen(),
        AdminTestsScreen(),
      ]) {
        await tester.pumpWidget(_wrap(screen, _adminAuth()));
        await tester.pumpAndSettle();
        expect(find.text('Admin Console'), findsOneWidget);
      }
    });
  });
}
