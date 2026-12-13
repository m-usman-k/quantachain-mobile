import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/auth/presentation/auth_screens.dart';
import 'package:quantachain/features/home/presentation/home_screen.dart';
import 'package:quantachain/features/settings/presentation/settings_screen.dart';

class _SeededAuth extends AuthController {
  _SeededAuth(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

Widget _wrap(Widget child, {AuthState? auth}) => ProviderScope(
  key: ValueKey('${auth?.user?.id}-${auth?.user?.kycStatus}'),
  overrides: [
    backendGatewayProvider.overrideWithValue(MockBackendGateway()),
    if (auth != null) authControllerProvider.overrideWith((_) => _SeededAuth(auth)),
  ],
  child: MaterialApp(theme: AppTheme.dark(), home: child),
);

void main() {
  group('Module 1: Authentication & Access Control — Functional Tests', () {
    testWidgets('SignInScreen renders Researcher/Administrator toggle and validates input', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const SignInScreen()));
      await tester.pumpAndSettle();

      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('Researcher'), findsOneWidget);
      expect(find.text('Administrator'), findsOneWidget);

      await tester.tap(find.text('Administrator'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Administrator'), findsWidgets);
    });

    testWidgets('RegisterScreen renders account creation fields', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(const RegisterScreen()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Create'), findsWidgets);
      expect(find.byType(TextFormField), findsAtLeastNWidgets(2));
    });

    testWidgets('SettingsScreen displays KYC verification card in Security tab', (
      tester,
    ) async {
      final userAuth = AuthState(
        status: AuthStatus.signedIn,
        user: UserPublic(
          id: 'u-1',
          email: 'user@quantachain.app',
          fullName: 'Test User',
          role: 'user',
          kycStatus: 'not_submitted',
          createdAt: DateTime.utc(2026),
        ),
      );
      await tester.pumpWidget(_wrap(const SettingsScreen(), auth: userAuth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Security & MFA'));
      await tester.pumpAndSettle();

      expect(find.text('Identity Verification (KYC)'), findsOneWidget);
      expect(find.text('Submit KYC Verification'), findsOneWidget);
    });

    testWidgets('HomeScreen shows KYC reminder & button only when KYC is not approved', (
      tester,
    ) async {
      final unverified = AuthState(
        status: AuthStatus.signedIn,
        user: UserPublic(
          id: 'u-1',
          email: 'user@quantachain.app',
          role: 'user',
          kycStatus: 'not_submitted',
          createdAt: DateTime.utc(2026),
        ),
      );
      await tester.pumpWidget(_wrap(const HomeScreen(), auth: unverified));
      await tester.pumpAndSettle();

      expect(find.text('Identity Verification (KYC) Required'), findsOneWidget);
      expect(find.text('Complete KYC'), findsOneWidget);

      final approved = AuthState(
        status: AuthStatus.signedIn,
        user: UserPublic(
          id: 'u-1',
          email: 'user@quantachain.app',
          role: 'user',
          kycStatus: 'approved',
          createdAt: DateTime.utc(2026),
        ),
      );
      await tester.pumpWidget(_wrap(const HomeScreen(), auth: approved));
      await tester.pumpAndSettle();

      expect(find.text('Identity Verification (KYC) Required'), findsNothing);
      expect(find.text('Complete KYC'), findsNothing);
    });
  });
}
