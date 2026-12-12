import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'failure.dart';

/// Maps platform and HTTP-level errors to [Failure]. Dio-specific mapping lives
/// in `backend_gateway.dart` (spec §5) and delegates here via [fromStatus].
class ErrorMapper {
  const ErrorMapper._();

  static Failure fromStatus(
    int status, {
    Map<String, String>? fieldErrors,
    int? retryAfterSeconds,
  }) {
    switch (status) {
      case 401:
        return const UnauthorizedFailure();
      case 403:
        return const ForbiddenFailure();
      case 404:
        return const NotFoundFailure();
      case 409:
        return const ConflictFailure();
      case 422:
        return ValidationFailure(fieldErrors ?? const {});
      case 426:
        return const UpgradeRequiredFailure();
      case 429:
        return RateLimitFailure(Duration(seconds: retryAfterSeconds ?? 5));
      case 503:
        return const MaintenanceFailure();
      default:
        if (status >= 500) return ServerFailure(status);
        return const UnexpectedFailure();
    }
  }

  static Failure fromError(Object error) {
    if (error is Failure) return error;
    if (error is TimeoutException || error is SocketException) {
      return const NetworkFailure();
    }
    if (error is FormatException || error is JsonUnsupportedObjectError) {
      return const ParseFailure();
    }
    return const UnexpectedFailure();
  }
}
