// Trade screen behaviour: order validation, confirmation sheet and feedback.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/trade/presentation/trade_screen.dart';

void main() {
  Future<void> pumpTrade(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendGatewayProvider.overrideWithValue(MockBackendGateway()),
        ],
        child: MaterialApp(theme: AppTheme.dark(), home: const TradeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> disposeTrade(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 300));
  }

  Finder amountField() => find.byType(TextFormField).last;

  testWidgets('zero amount shows the quantity error and no sheet', (
    tester,
  ) async {
    await pumpTrade(tester);
    await tester.ensureVisible(amountField());
    await tester.enterText(amountField(), '0');
    await tester.pump();
    await tapVisible(tester, find.text('BUY BTC'));
    expect(find.text('Quantity must be greater than zero.'), findsOneWidget);
    expect(find.text('Confirm Paper Order'), findsNothing);
    await disposeTrade(tester);
  });

  testWidgets('limit order without a price is rejected', (tester) async {
    await pumpTrade(tester);
    await tapVisible(tester, find.text('Limit'));
    await tester.ensureVisible(amountField());
    await tester.enterText(amountField(), '0.001');
    await tester.pump();
    await tapVisible(tester, find.text('BUY BTC'));
    expect(
      find.text('Limit price must be greater than zero for limit orders.'),
      findsOneWidget,
    );
    await disposeTrade(tester);
  });

  testWidgets('selling more than the position is rejected', (tester) async {
    await pumpTrade(tester);
    await tapVisible(tester, find.text('SELL').first);
    await tester.ensureVisible(amountField());
    await tester.enterText(amountField(), '1');
    await tester.pump();
    await tapVisible(tester, find.text('SELL BTC'));
    expect(
      find.textContaining('Insufficient virtual position'),
      findsOneWidget,
    );
    await disposeTrade(tester);
  });

  testWidgets('percent preset fills the amount field', (tester) async {
    await pumpTrade(tester);
    final preset = find.text('50%');
    await tester.ensureVisible(preset);
    await tester.tap(preset);
    await tester.pump();
    final field = tester.widget<TextFormField>(amountField());
    expect(field.controller?.text, isNotEmpty);
    await disposeTrade(tester);
  });

  testWidgets('valid buy opens the sheet and places the order', (tester) async {
    await pumpTrade(tester);
    await tester.ensureVisible(amountField());
    await tester.enterText(amountField(), '0.001');
    await tester.pump();
    await tapVisible(tester, find.text('BUY BTC'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Paper Order'), findsOneWidget);
    expect(find.text('Confirm Order'), findsOneWidget);

    await tester.tap(find.text('Confirm Order'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Paper order'), findsOneWidget);
    expect(find.text('Confirm Paper Order'), findsNothing);
    await disposeTrade(tester);
  });

  testWidgets('cancelling the sheet places nothing', (tester) async {
    await pumpTrade(tester);
    await tester.ensureVisible(amountField());
    await tester.enterText(amountField(), '0.001');
    await tester.pump();
    await tapVisible(tester, find.text('BUY BTC'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Paper Order'), findsNothing);
    expect(find.textContaining('Paper order'), findsNothing);
    await disposeTrade(tester);
  });
}
