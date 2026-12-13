import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/markets/presentation/markets_screen.dart';

class _SeededAuth extends AuthController {
  _SeededAuth(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

void main() {
  group('Module 2: Multi-Source Data Aggregation — Functional Tests', () {
    testWidgets('MarketsScreen renders market overview, chart, and asset list', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendGatewayProvider.overrideWithValue(MockBackendGateway()),
            authControllerProvider.overrideWith(
              (_) => _SeededAuth(
                AuthState(
                  status: AuthStatus.signedIn,
                  user: UserPublic(
                    id: 'u-1',
                    email: 'user@quantachain.app',
                    role: 'user',
                    createdAt: DateTime.utc(2026),
                  ),
                ),
              ),
            ),
          ],
          child: MaterialApp(theme: AppTheme.dark(), home: const MarketsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Markets'), findsWidgets);
      expect(find.textContaining('BTC'), findsWidgets);
      expect(find.textContaining('ETH'), findsWidgets);
    });
  });
}
