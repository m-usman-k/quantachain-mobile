// End-to-end smoke test of the real app on a real device or emulator.
//
// Runs against the deterministic mock gateway, so it needs no network and no
// backend. Run it with:
//
//   flutter test integration_test/app_test.dart -d <device>
//
// For the live backend instead, see live_backend_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:quantachain/app.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/widgets/data_state_view.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendGatewayProvider.overrideWithValue(MockBackendGateway()),
        ],
        child: const QuantaChainApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('sign in → home → all five tabs', (tester) async {
    await pumpApp(tester);

    // Sign-in screen.
    expect(find.text('Sign in to QuantaChain'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).first,
      'researcher@quantachain.local',
    );
    await tester.enterText(find.byType(TextFormField).last, 'Secret123');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // Home.
    expect(find.text('Track, Analyze & Simulate'), findsOneWidget);
    expect(find.text("Today's Crypto Prices"), findsOneWidget);

    // Markets tab → open a market.
    await tester.tap(find.text('Markets'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('All Tracked Markets'), findsOneWidget);
    await tester.tap(find.text('BTC/USDT').first);
    await tester.pump(const Duration(seconds: 1));

    // Trade tab.
    await tester.tap(find.text('Trade'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('SIMULATION MODE'), findsOneWidget);
    expect(find.text('Spot Order'), findsOneWidget);

    // Research tab.
    await tester.tap(find.text('Research'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Research Portal'), findsOneWidget);

    // More tab.
    await tester.tap(find.text('More'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Modules'), findsOneWidget);
    expect(find.text('Account & Settings'), findsOneWidget);

    // Dispose the app so its timers/streams are cancelled.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('home shows live ticker values and switches hero pair', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.enterText(
      find.byType(TextFormField).first,
      'researcher@quantachain.local',
    );
    await tester.enterText(find.byType(TextFormField).last, 'Secret123');
    await tester.tap(find.text('Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    // The Binance stream (mocked) should have delivered at least one ticker.
    expect(find.text('Binance WS'), findsOneWidget);

    // Hero pair switch: the kicker follows the selected pair.
    expect(find.text('BITCOIN SPOT'), findsOneWidget);
    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedTabs),
        matching: find.text('ETH'),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('ETHEREUM SPOT'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // Real network check against the deployed backend (or API_BASE_URL).
  // Opt-in so the suite stays deterministic offline:
  //   flutter test integration_test/app_test.dart -d <device> \
  //     --dart-define=LIVE_BACKEND=true
  const runLive = bool.fromEnvironment('LIVE_BACKEND');
  testWidgets('live backend answers public market endpoints', (tester) async {
    final gateway = HttpBackendGateway();
    // ignore: avoid_print
    print('API base URL: ${BackendConfig.apiBaseUrl}');

    final overview = await gateway.getMarketOverview(limit: 10);
    expect(
      overview.isSuccess,
      isTrue,
      reason: 'GET /market/overview failed: ${overview.errorOrNull?.message}',
    );

    final assets = await gateway.getMarketAssets(tab: 'hot', limit: 20);
    expect(
      assets.isSuccess,
      isTrue,
      reason: 'GET /market/assets failed: ${assets.errorOrNull?.message}',
    );

    final tickers = await gateway.fetchBinanceTickers24h(const ['BTC', 'ETH']);
    expect(tickers, isNotEmpty);
  }, skip: !runLive);
}
