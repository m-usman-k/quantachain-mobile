import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/app.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  testWidgets('sign in → home → all five tabs render on the mock backend', (
    tester,
  ) async {
    final mock = MockBackendGateway();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendGatewayProvider.overrideWithValue(mock)],
        child: const QuantaChainApp(),
      ),
    );
    await tester.pumpAndSettle();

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
    expect(find.text('QuantaChain'), findsOneWidget);
    expect(find.text('Track, Analyze & Simulate'), findsOneWidget);

    // Markets tab.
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
}
