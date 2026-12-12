import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/app.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  testWidgets(
    'admin signs in from the admin login option and browses the console',
    (tester) async {
      final mock = MockBackendGateway();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [backendGatewayProvider.overrideWithValue(mock)],
          child: const QuantaChainApp(),
        ),
      );
      await tester.pumpAndSettle();

      // The admin login option on the sign-in screen.
      expect(find.text('Researcher'), findsOneWidget);
      await tester.tap(find.text('Administrator'));
      await tester.pump();
      expect(find.text('Administrator Sign in'), findsOneWidget);
      expect(find.textContaining('enforced by the server'), findsOneWidget);

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@quantachain.app',
      );
      await tester.enterText(find.byType(TextFormField).last, 'Admin1234!');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));

      // Landed in the admin console.
      expect(find.text('System Health'), findsOneWidget);
      expect(find.text('REGISTERED USERS'), findsOneWidget);

      // Sources & jobs.
      await tester.tap(find.text('Sources'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Ingestion Sources'), findsOneWidget);
      expect(find.text('Background Job Scheduler'), findsOneWidget);

      // Models.
      await tester.tap(find.text('Models'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Registered AI Models'), findsOneWidget);
      expect(find.text('Forecasting Signal Weights'), findsOneWidget);

      // Users.
      await tester.tap(find.text('Users'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Registered Accounts'), findsOneWidget);
      expect(find.text('admin@quantachain.app'), findsOneWidget);

      // Audit.
      await tester.tap(find.text('Audit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Hash-Chained Audit Events'), findsOneWidget);
      expect(find.text('Recent Application Logs'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
