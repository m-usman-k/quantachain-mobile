/// Sealed failure model (spec §6). No raw exception may reach the UI.
sealed class Failure {
  const Failure(this.message);

  /// Plain, human-readable message. Never a stack trace or raw server text.
  final String message;

  @override
  String toString() => '$runtimeType($message)';
}

/// Offline, DNS failure or timeout.
final class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'You are offline.']);
}

final class ServerFailure extends Failure {
  const ServerFailure(this.statusCode, [super.message = 'Server error.']);
  final int statusCode;
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure([super.message = 'Your session has expired.']);
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure([super.message = 'You do not have access.']);
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'Not found.']);
}

final class ValidationFailure extends Failure {
  const ValidationFailure(
    this.fieldErrors, [
    super.message = 'Please check the highlighted fields.',
  ]);
  final Map<String, String> fieldErrors;
}

final class RateLimitFailure extends Failure {
  const RateLimitFailure(this.retryAfter)
    : super('Too many requests, please wait.');
  final Duration retryAfter;
}

final class ConflictFailure extends Failure {
  const ConflictFailure([super.message = 'This conflicts with existing data.']);
}

final class StaleDataFailure extends Failure {
  const StaleDataFailure([
    super.message = 'Market data is stale. Order submission is disabled.',
  ]);
}

final class ExchangeFailure extends Failure {
  const ExchangeFailure(this.code, String message) : super(message);
  final String code;
}

/// An order submission timed out; status must be resolved, never resubmitted.
final class UnknownExecutionFailure extends Failure {
  const UnknownExecutionFailure(this.clientOrderId)
    : super('Execution status unknown. Do not submit again.');
  final String clientOrderId;
}

final class MaintenanceFailure extends Failure {
  const MaintenanceFailure([
    super.message = 'QuantaChain is under maintenance.',
  ]);
}

final class UpgradeRequiredFailure extends Failure {
  const UpgradeRequiredFailure([
    super.message = 'Please update the app to continue.',
  ]);
}

final class ParseFailure extends Failure {
  const ParseFailure([super.message = 'Unexpected data received.']);
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure([super.message = 'Something went wrong.']);
}
