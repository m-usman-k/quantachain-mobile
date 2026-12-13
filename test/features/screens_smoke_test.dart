// Smoke tests: every screen must mount, load and dispose cleanly on the
// mock gateway at phone size. Interactions are covered further down.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/errors/failure.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/app.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';
import 'package:quantachain/features/admin/presentation/admin_audit_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_health_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_models_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_shell.dart';
import 'package:quantachain/features/admin/presentation/admin_sources_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_users_screen.dart';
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

/// Returns an error for the overview endpoint while everything else works,
/// so the screen's error state can be asserted.
class _FailingOverviewGateway extends MockBackendGateway {
  @override
  Future<Result<MarketOverview, Failure>> getMarketOverview({int limit = 50}) async =>
      const Err(NetworkFailure());
}

/// Returns a network error for every login attempt.
class _FailingLoginGateway extends MockBackendGateway {
  @override
  Future<Result<AuthResponse, Failure>> login({
    required String email,
    required String password,
  }) async => const Err(NetworkFailure());
}

/// A real AuthController pre-seeded with a signed-in state (e.g. an admin).
class _SeededAuthController extends AuthController {
  _SeededAuthController(AuthState initial)
    : super(MockBackendGateway(), TokenStorage()) {
    state = initial;
  }
}

AuthState _adminAuthState() => AuthState(
  status: AuthStatus.signedIn,
  user: UserPublic(
    id: 'admin-1',
    email: 'admin@quantachain.app',
    fullName: 'Admin User',
    role: 'admin',
    createdAt: DateTime.utc(2026),
  ),
);

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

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
          if (authState != null)
            authControllerProvider.overrideWith(
              (ref) => _SeededAuthController(authState),
            ),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> disposeScreen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  group('every screen mounts and disposes cleanly', () {
    final screens = <String, Widget>{
      'home': const HomeScreen(),
      'markets': const MarketsScreen(),
      'trade': const TradeScreen(),
      'research': const ResearchScreen(),
      'sentiment': const SentimentScreen(),
      'forecasts': const ForecastsScreen(),
      'risk': const RiskScreen(),
      'onchain': const OnchainScreen(),
      'alerts': const AlertsScreen(),
      'settings': const SettingsScreen(),
      'more': const MoreScreen(),
      'admin shell': const AdminShell(
        title: 'Admin Console',
        child: SizedBox(),
      ),
      'admin users': const AdminUsersScreen(),
      'admin sources': const AdminSourcesScreen(),
      'admin models': const AdminModelsScreen(),
      'admin audit': const AdminAuditScreen(),
      'admin health': const AdminHealthScreen(),
      'sign in': const SignInScreen(),
      'register': const RegisterScreen(),
      'account recovery': const AccountRecoveryScreen(),
    };

    for (final entry in screens.entries) {
      testWidgets('${entry.key} renders', (tester) async {
        await pumpScreen(tester, entry.value);
        expect(tester.takeException(), isNull);
        await disposeScreen(tester);
      });
    }
  });

  group('key content is visible', () {
    final expectations = <String, (Widget, String)>{
      'home': (const HomeScreen(), 'Track, Analyze & Simulate'),
      'markets': (const MarketsScreen(), 'Markets'),
      'trade': (const TradeScreen(), 'Spot Paper Trading'),
      'research': (const ResearchScreen(), 'Research Portal'),
      'sentiment': (const SentimentScreen(), 'News & Sentiment'),
      'forecasts': (const ForecastsScreen(), 'Forecasts'),
      'risk': (const RiskScreen(), 'Risk & Contract Analysis'),
      'onchain': (const OnchainScreen(), 'On-Chain Intelligence'),
      'alerts': (const AlertsScreen(), 'Alerts'),
      'settings': (const SettingsScreen(), 'Account & Settings'),
      'more': (const MoreScreen(), 'Modules'),
      'admin users': (const AdminUsersScreen(), 'User Administration'),
      'admin sources': (const AdminSourcesScreen(), 'Sources & Jobs'),
      'admin models': (const AdminModelsScreen(), 'Model Controls'),
      'admin audit': (const AdminAuditScreen(), 'Audit Trail & Logs'),
      'admin health': (const AdminHealthScreen(), 'System Health'),
    };

    for (final entry in expectations.entries) {
      final (screen, text) = entry.value;
      testWidgets('${entry.key} shows "$text"', (tester) async {
        await pumpScreen(
          tester,
          screen,
          authState: entry.key.startsWith('admin') ? _adminAuthState() : null,
        );
        expect(find.text(text), findsOneWidget);
        await disposeScreen(tester);
      });
    }
  });

  group('screen behaviour', () {
    testWidgets('home shows a loading state before data arrives', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendGatewayProvider.overrideWithValue(MockBackendGateway()),
          ],
          child: MaterialApp(theme: AppTheme.dark(), home: const HomeScreen()),
        ),
      );
      expect(find.text('Loading markets…'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Loading markets…'), findsNothing);
      await disposeScreen(tester);
    });

    testWidgets('home shows the offline error state when the overview fails', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const HomeScreen(),
        gateway: _FailingOverviewGateway(),
      );
      expect(find.text('You are offline.'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('home table tabs switch without error', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      for (final tab in ['gainers', 'losers', 'volume', 'hot']) {
        await tester.tap(find.text(tab));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
      await disposeScreen(tester);
    });

    testWidgets('home hero pair tabs switch without error', (tester) async {
      await pumpScreen(tester, const HomeScreen());
      for (final pair in ['ETH', 'SOL', 'BTC']) {
        await tester.tap(find.text(pair).first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
      await disposeScreen(tester);
    });

    testWidgets('markets asset tabs switch without error', (tester) async {
      await pumpScreen(tester, const MarketsScreen());
      for (final tab in ['gainers', 'losers', 'volume', 'hot']) {
        final finder = find.text(tab);
        if (finder.evaluate().isEmpty) continue;
        await tester.tap(finder.first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      }
      await disposeScreen(tester);
    });

    testWidgets('sign-in with the mock gateway reaches home', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendGatewayProvider.overrideWithValue(MockBackendGateway()),
          ],
          child: const QuantaChainApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Sign in to QuantaChain'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'researcher@quantachain.local',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Secret123');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Track, Analyze & Simulate'), findsOneWidget);
      await disposeScreen(tester);
    });

    testWidgets('sign-in failure shows the unreachable message', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendGatewayProvider.overrideWithValue(_FailingLoginGateway()),
          ],
          child: const QuantaChainApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'researcher@quantachain.local',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Secret123');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Backend unreachable. Check your connection.'), findsOneWidget);
      await disposeScreen(tester);
    });
  });
}
