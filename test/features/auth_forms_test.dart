// Auth form behaviour: validation messages, MFA step, session card and the
// account recovery flow.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/app.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/errors/failure.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/auth/presentation/auth_screens.dart';

class _MfaGateway extends MockBackendGateway {
  @override
  Future<Result<AuthResponse, Failure>> login({
    required String email,
    required String password,
  }) async => const Success(
    AuthResponse(mfaRequired: true, mfaToken: 'mfa-token-1'),
  );

  @override
  Future<Result<AuthResponse, Failure>> verifyMfa({
    required String mfaToken,
    required String code,
  }) async => Success(
    AuthResponse(
      mfaRequired: false,
      tokens: const TokenPair(accessToken: 'a', refreshToken: 'r'),
      user: UserPublic(
        id: 'u-1',
        email: 'researcher@example.com',
        createdAt: DateTime.utc(2026),
      ),
    ),
  );
}

class _FailingRegisterGateway extends MockBackendGateway {
  @override
  Future<Result<AuthResponse, Failure>> register({
    required String email,
    required String password,
    String? fullName,
  }) async => const Err(ValidationFailure({}, 'Email already registered.'));
}

class _MemoryTokenStorage extends TokenStorage {
  TokenPair? _tokens;

  @override
  Future<TokenPair?> read() async => _tokens;

  @override
  Future<void> write(TokenPair? tokens) async => _tokens = tokens;
}

class _SeededAuthController extends AuthController {
  _SeededAuthController(AuthState initial)
    : super(MockBackendGateway(), _MemoryTokenStorage()) {
    state = initial;
  }
}

AuthState _signedInState() => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'u-1',
    email: 'researcher@example.com',
    createdAt: DateTime.utc(2026),
  ),
);

void main() {
  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen, {
    BackendGateway? gateway,
    AuthState? authState,
  }) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendGatewayProvider.overrideWithValue(
            gateway ?? MockBackendGateway(),
          ),
          tokenStorageProvider.overrideWithValue(_MemoryTokenStorage()),
          if (authState != null)
            authControllerProvider.overrideWith(
              (ref) => _SeededAuthController(authState),
            ),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> pumpApp(WidgetTester tester, {BackendGateway? gateway}) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendGatewayProvider.overrideWithValue(
            gateway ?? MockBackendGateway(),
          ),
          tokenStorageProvider.overrideWithValue(_MemoryTokenStorage()),
        ],
        child: const QuantaChainApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> disposeScreen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  group('sign in screen', () {
    testWidgets('admin tab switches the heading both ways', (tester) async {
      await pumpScreen(tester, const SignInScreen());
      expect(find.text('Sign in to QuantaChain'), findsOneWidget);

      await tester.tap(find.text('Administrator'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Administrator Sign in'), findsOneWidget);
      expect(find.text('Access the operations console'), findsOneWidget);

      await tester.tap(find.text('Researcher'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Sign in to QuantaChain'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('signed-in state shows the active session card and signs out', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const SignInScreen(),
        authState: _signedInState(),
      );
      expect(find.text('Active Session'), findsOneWidget);
      expect(
        find.text('Signed in as researcher@example.com'),
        findsOneWidget,
      );

      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to QuantaChain'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('MFA challenge appears and a valid code signs in', (
      tester,
    ) async {
      await pumpApp(tester, gateway: _MfaGateway());
      await tester.enterText(
        find.byType(TextFormField).first,
        'researcher@quantachain.local',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Secret123');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Verification code'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '123456');
      await tester.tap(find.text('Verify MFA'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Track, Analyze & Simulate'), findsOneWidget);
      await disposeScreen(tester);
    });
  });

  group('register screen', () {
    Future<void> fillRegister(
      WidgetTester tester, {
      required String password,
    }) async {
      await tester.enterText(find.byType(TextFormField).at(0), 'Researcher');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'researcher@quantachain.local',
      );
      await tester.enterText(find.byType(TextFormField).at(2), password);
      await tester.tap(find.text('Create account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('short password is rejected client-side', (tester) async {
      await pumpScreen(tester, const RegisterScreen());
      await fillRegister(tester, password: 'Ab1');
      expect(
        find.text('Password must be at least 8 characters.'),
        findsOneWidget,
      );
      await disposeScreen(tester);
    });

    testWidgets('missing uppercase letter is rejected', (tester) async {
      await pumpScreen(tester, const RegisterScreen());
      await fillRegister(tester, password: 'abcdefg1');
      expect(
        find.text(
          'Password must include at least one uppercase letter and one digit.',
        ),
        findsOneWidget,
      );
      await disposeScreen(tester);
    });

    testWidgets('missing digit is rejected', (tester) async {
      await pumpScreen(tester, const RegisterScreen());
      await fillRegister(tester, password: 'ABCDEFGH');
      expect(
        find.text(
          'Password must include at least one uppercase letter and one digit.',
        ),
        findsOneWidget,
      );
      await disposeScreen(tester);
    });

    testWidgets('gateway failure is shown and the screen stays', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const RegisterScreen(),
        gateway: _FailingRegisterGateway(),
      );
      await fillRegister(tester, password: 'Abcdefg1');
      expect(find.text('Email already registered.'), findsOneWidget);
      expect(find.byType(RegisterScreen), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('successful registration navigates to home', (tester) async {
      await pumpApp(tester);
      await tester.tap(find.text('Register'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).at(0), 'Researcher');
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'researcher@quantachain.local',
      );
      await tester.enterText(find.byType(TextFormField).at(2), 'Abcdefg1');
      await tester.tap(find.text('Create account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Track, Analyze & Simulate'), findsOneWidget);
      await disposeScreen(tester);
    });
  });

  group('account recovery', () {
    testWidgets('requesting a token moves to the reset step', (tester) async {
      await pumpScreen(tester, const AccountRecoveryScreen());
      expect(find.text('Request recovery token'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'researcher@quantachain.local',
      );
      await tester.tap(find.text('Request recovery token'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Recovery token'), findsOneWidget);
      expect(find.text('New password'), findsOneWidget);
      expect(find.text('Reset password'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('a provided token starts at the reset step', (tester) async {
      await pumpScreen(
        tester,
        const AccountRecoveryScreen(initialToken: 'token-1'),
      );
      expect(find.text('Recovery token'), findsOneWidget);
      expect(find.text('Request recovery token'), findsNothing);
      await disposeScreen(tester);
    });

    testWidgets('resetting the password shows the done message', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const AccountRecoveryScreen(initialToken: 'token-1'),
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'NewPass123');
      await tester.tap(find.text('Reset password'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('Password updated and prior sessions revoked.'),
        findsOneWidget,
      );
      await disposeScreen(tester);
    });

    testWidgets('a failing reset shows the error', (tester) async {
      await pumpScreen(
        tester,
        const AccountRecoveryScreen(initialToken: 'token-1'),
        gateway: _FailingResetGateway(),
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'NewPass123');
      await tester.tap(find.text('Reset password'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Recovery token expired.'), findsOneWidget);
      await disposeScreen(tester);
    });
  });
}

class _FailingResetGateway extends MockBackendGateway {
  @override
  Future<Result<void, Failure>> resetPassword({
    required String token,
    required String newPassword,
  }) async => const Err(ValidationFailure({}, 'Recovery token expired.'));
}
