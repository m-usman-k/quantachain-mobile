import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/alerts/presentation/alerts_screen.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/forecasts/presentation/forecasts_screen.dart';
import 'package:quantachain/features/home/presentation/home_screen.dart';
import 'package:quantachain/features/more/presentation/more_screen.dart';
import 'package:quantachain/features/onchain/presentation/onchain_screen.dart';
import 'package:quantachain/features/research/presentation/research_screen.dart';
import 'package:quantachain/features/risk/presentation/risk_screen.dart';
import 'package:quantachain/features/sentiment/presentation/sentiment_screen.dart';

class _SeededAuth extends AuthController {
  _SeededAuth(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

void main() {
  group('Full Application (Remaining 70% Modules) — Functional Tests', () {
    testWidgets('All intelligence, alerts, home & more screens mount and settle', (
      tester,
    ) async {
      final auth = AuthState(
        status: AuthStatus.signedIn,
        user: UserPublic(
          id: 'u-1',
          email: 'user@quantachain.app',
          fullName: 'Test Researcher',
          role: 'user',
          createdAt: DateTime.utc(2026),
        ),
      );

      for (final screen in const [
        HomeScreen(),
        OnchainScreen(),
        SentimentScreen(),
        ForecastsScreen(),
        RiskScreen(),
        ResearchScreen(),
        AlertsScreen(),
        MoreScreen(),
      ]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              backendGatewayProvider.overrideWithValue(MockBackendGateway()),
              authControllerProvider.overrideWith((_) => _SeededAuth(auth)),
            ],
            child: MaterialApp(theme: AppTheme.dark(), home: screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Scaffold), findsOneWidget);
      }

      expect(find.text('Wallets'), findsOneWidget);
    });
  });
}
