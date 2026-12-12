import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/alerts/presentation/alerts_screen.dart';
import 'package:quantachain/features/auth/presentation/auth_screens.dart';
import 'package:quantachain/features/forecasts/presentation/forecasts_screen.dart';
import 'package:quantachain/features/home/presentation/home_screen.dart';
import 'package:quantachain/features/markets/presentation/markets_screen.dart';
import 'package:quantachain/features/more/presentation/more_screen.dart';
import 'package:quantachain/features/onchain/presentation/onchain_screen.dart';
import 'package:quantachain/features/research/presentation/research_screen.dart';
import 'package:quantachain/features/risk/presentation/risk_screen.dart';
import 'package:quantachain/features/sentiment/presentation/sentiment_screen.dart';
import 'package:quantachain/features/settings/presentation/settings_screen.dart';
import 'package:quantachain/features/trade/presentation/trade_screen.dart';

/// Every screen must render at 360x640 with text scale 1.3 in both themes
/// without a layout overflow.
void main() {
  final screens = <String, Widget>{
    'Home': const HomeScreen(),
    'Markets': const MarketsScreen(),
    'Trade': const TradeScreen(),
    'Onchain': const OnchainScreen(),
    'Sentiment': const SentimentScreen(),
    'Forecasts': const ForecastsScreen(),
    'Risk': const RiskScreen(),
    'Research': const ResearchScreen(),
    'Settings': const SettingsScreen(),
    'Alerts': const AlertsScreen(),
    'More': const MoreScreen(),
    'Sign in': const SignInScreen(),
    'Register': const RegisterScreen(),
    'Recovery': const AccountRecoveryScreen(),
  };

  for (final theme in ['dark', 'light']) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} has no overflow ($theme, 360x640 @1.3x)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              backendGatewayProvider.overrideWithValue(MockBackendGateway()),
            ],
            child: MaterialApp(
              theme: theme == 'dark' ? AppTheme.dark() : AppTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: const Size(360, 640),
                  textScaler: const TextScaler.linear(1.3),
                ),
                child: child!,
              ),
              home: entry.value,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(seconds: 1));

        expect(tester.takeException(), isNull);

        // Dispose so timers and stream subscriptions are cancelled.
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
