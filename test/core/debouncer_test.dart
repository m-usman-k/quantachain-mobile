import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/utils/debouncer.dart';

void main() {
  test('defaults to 300 ms delay', () {
    final debouncer = Debouncer();
    addTearDown(debouncer.dispose);

    expect(debouncer.delay, const Duration(milliseconds: 300));
    expect(debouncer.isActive, isFalse);
  });

  testWidgets('waits full 300 ms and coalesces rapid calls to final callback', (
    tester,
  ) async {
    final debouncer = Debouncer();
    addTearDown(debouncer.dispose);
    final calls = <String>[];

    debouncer(() => calls.add('b'));
    expect(debouncer.isActive, isTrue);

    await tester.pump(const Duration(milliseconds: 200));
    expect(calls, isEmpty);

    // Supersede pending call; timer resets for another 300 ms.
    debouncer(() => calls.add('btc'));
    await tester.pump(const Duration(milliseconds: 299));
    expect(calls, isEmpty);
    expect(debouncer.isActive, isTrue);

    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, ['btc']);
    expect(debouncer.isActive, isFalse);
  });

  testWidgets('cancel prevents pending callback from running', (tester) async {
    final debouncer = Debouncer();
    addTearDown(debouncer.dispose);
    var called = false;

    debouncer(() => called = true);
    expect(debouncer.isActive, isTrue);

    await tester.pump(const Duration(milliseconds: 150));
    debouncer.cancel();
    expect(debouncer.isActive, isFalse);

    await tester.pump(const Duration(milliseconds: 300));
    expect(called, isFalse);
  });

  testWidgets('dispose cancels pending timer without firing', (tester) async {
    final debouncer = Debouncer();
    var called = false;

    debouncer(() => called = true);
    expect(debouncer.isActive, isTrue);

    debouncer.dispose();
    expect(debouncer.isActive, isFalse);

    await tester.pump(const Duration(milliseconds: 500));
    expect(called, isFalse);
  });
}
