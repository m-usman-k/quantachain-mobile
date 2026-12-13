import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/app.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/theme_mode_provider.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';

class _SeededAuth extends AuthController {
  _SeededAuth(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

void main() {
  group('Automated Regression Suite — Full Application', () {
    testWidgets('Full app boots signed-in session and switches theme cleanly', (
      tester,
    ) async {
      final auth = AuthState(
        status: AuthStatus.signedIn,
        user: UserPublic(
          id: 'u-1',
          email: 'researcher@quantachain.local',
          fullName: 'Demo Researcher',
          role: 'admin',
          kycStatus: 'approved',
          createdAt: DateTime.utc(2026),
        ),
      );

      final container = ProviderContainer(
        overrides: [
          backendGatewayProvider.overrideWithValue(MockBackendGateway()),
          authControllerProvider.overrideWith((_) => _SeededAuth(auth)),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const QuantaChainApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MaterialApp), findsOneWidget);
      await container
          .read(themeModeProvider.notifier)
          .setThemeMode(ThemeMode.light);
      await tester.pumpAndSettle();
      expect(container.read(themeModeProvider), ThemeMode.light);
    });
  });
}
