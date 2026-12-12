import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/app.dart';

void main() {
  testWidgets('app boots to Sign in when signed out', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: QuantaChainApp()));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to QuantaChain'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
