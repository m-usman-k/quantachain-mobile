import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/errors/error_mapper.dart';
import 'package:quantachain/core/errors/failure.dart';

void main() {
  test('status codes map to failures', () {
    expect(ErrorMapper.fromStatus(401), isA<UnauthorizedFailure>());
    expect(ErrorMapper.fromStatus(403), isA<ForbiddenFailure>());
    expect(ErrorMapper.fromStatus(404), isA<NotFoundFailure>());
    expect(ErrorMapper.fromStatus(409), isA<ConflictFailure>());
    expect(ErrorMapper.fromStatus(422), isA<ValidationFailure>());
    expect(ErrorMapper.fromStatus(426), isA<UpgradeRequiredFailure>());
    expect(ErrorMapper.fromStatus(503), isA<MaintenanceFailure>());
    expect(ErrorMapper.fromStatus(500), isA<ServerFailure>());
  });
  test('429 respects Retry-After', () {
    final f = ErrorMapper.fromStatus(429, retryAfterSeconds: 12);
    expect((f as RateLimitFailure).retryAfter, const Duration(seconds: 12));
  });
  test('exceptions map without leaking', () {
    expect(ErrorMapper.fromError(TimeoutException('x')), isA<NetworkFailure>());
    expect(
      ErrorMapper.fromError(const SocketException('x')),
      isA<NetworkFailure>(),
    );
    expect(
      ErrorMapper.fromError(const FormatException('x')),
      isA<ParseFailure>(),
    );
    expect(ErrorMapper.fromError(StateError('x')), isA<UnexpectedFailure>());
  });
}
