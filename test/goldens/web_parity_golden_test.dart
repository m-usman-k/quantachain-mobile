import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/auth/presentation/auth_screens.dart';

/// Dark/light goldens for the web-parity screens.
/// Refresh with `flutter test test/goldens/ --update-goldens`.
void main() {
  // Only screens whose rendering is deterministic are golden-tested. The
  // market screens show wall-clock-derived timestamps, which made their
  // goldens flaky; they are covered by the overflow audit and flow tests.
  final screens = <String, Widget>{'sign_in': const SignInScreen()};

  for (final dark in [true, false]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} golden ${dark ? 'dark' : 'light'}', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              backendGatewayProvider.overrideWithValue(MockBackendGateway()),
            ],
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: dark ? AppTheme.dark() : AppTheme.light(),
              home: entry.value,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(seconds: 1));

        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile(
            'goldens/${entry.key}_${dark ? 'dark' : 'light'}.png',
          ),
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
