import 'dart:async';

/// Coalesces rapid invocations until [delay] elapses without new calls.
class Debouncer {
  Debouncer({this.delay = const Duration(milliseconds: 300)});

  final Duration delay;
  Timer? _timer;

  /// Whether a debounced callback is currently pending.
  bool get isActive => _timer?.isActive ?? false;

  /// Cancels any active timer and schedules [action] after [delay].
  void call(void Function() action) {
    _timer?.cancel();
    _timer = Timer(delay, () {
      _timer = null;
      action();
    });
  }

  /// Cancels any pending timer without invoking its callback.
  void cancel() {
    _timer?.cancel();
    _timer = null;
  }

  /// Releases pending timers when the owning controller or widget unmounts.
  void dispose() => cancel();
}
