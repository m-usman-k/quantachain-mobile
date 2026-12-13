// HTTP-layer behaviour of HttpBackendGateway: request construction (paths,
// query params, bodies, auth headers) and failure mapping. Uses a fake Dio
// adapter, so nothing leaves the process.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/errors/failure.dart';

class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this.onFetch);

  final Future<ResponseBody> Function(RequestOptions options) onFetch;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    requests.add(options);
    return onFetch(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(
  int status,
  Object? body, {
  Map<String, List<String>>? headers,
}) => ResponseBody.fromString(
  body == null ? '' : jsonEncode(body),
  status,
  headers: {
    'content-type': ['application/json'],
    ...?headers,
  },
);

Map<String, dynamic> _authBody() => {
  'mfa_required': false,
  'tokens': {
    'access_token': 'access-1',
    'refresh_token': 'refresh-1',
    'token_type': 'bearer',
    'expires_in': 1800,
  },
  'user': {
    'id': 'u-1',
    'email': 'researcher@example.com',
    'created_at': '2026-01-01T00:00:00Z',
  },
};

void main() {
  late _MockHttpAdapter adapter;

  HttpBackendGateway build(
    Future<ResponseBody> Function(RequestOptions) onFetch,
  ) {
    adapter = _MockHttpAdapter(onFetch);
    final dio = Dio(BaseOptions(baseUrl: BackendConfig.apiBaseUrl));
    dio.httpClientAdapter = adapter;
    final refreshDio = Dio(BaseOptions(baseUrl: BackendConfig.apiBaseUrl));
    refreshDio.httpClientAdapter = _MockHttpAdapter(onFetch);
    return HttpBackendGateway(dio: dio, refreshDio: refreshDio);
  }

  group('request construction', () {
    test('login posts JSON credentials to /auth/login', () async {
      final gateway = build((o) async => _json(200, _authBody()));
      final result = await gateway.login(
        email: 'researcher@example.com',
        password: 'Secret123',
      );
      expect(result.isSuccess, isTrue);
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/auth/login');
      expect(request.data, {
        'email': 'researcher@example.com',
        'password': 'Secret123',
      });
    });

    test('register includes full_name only when provided', () async {
      final gateway = build((o) async => _json(200, _authBody()));
      await gateway.register(
        email: 'a@b.com',
        password: 'Secret123',
        fullName: 'Researcher One',
      );
      expect(adapter.requests.single.data, {
        'email': 'a@b.com',
        'password': 'Secret123',
        'full_name': 'Researcher One',
      });
    });

    test('market assets sends tab and limit as query parameters', () async {
      final gateway = build(
        (o) async => _json(200, [
          {'symbol': 'BTC', 'name': 'Bitcoin', 'price': 100},
        ]),
      );
      final result = await gateway.getMarketAssets(
        tab: 'gainers',
        limit: 7,
      );
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull, hasLength(1));
      final request = adapter.requests.single;
      expect(request.path, '/market/assets');
      expect(request.queryParameters, {'tab': 'gainers', 'limit': 7});
    });

    test('market overview sends the limit', () async {
      final gateway = build((o) async => _json(200, {}));
      await gateway.getMarketOverview(limit: 3);
      expect(adapter.requests.single.queryParameters, {'limit': 3});
    });

    test('symbols are path-encoded', () async {
      final gateway = build((o) async => _json(200, {}));
      await gateway.getMarketAsset('BTC/USDT');
      expect(adapter.requests.single.path, '/market/assets/BTC%2FUSDT');
    });
  });

  group('auth headers', () {
    test('Authorization is attached once tokens are set', () async {
      final gateway = build((o) async => _json(200, []));
      gateway.setTokens(
        const TokenPair(accessToken: 'tok-1', refreshToken: 'r-1'),
      );
      await gateway.getMarketAssets();
      final header = adapter.requests.single.headers['Authorization'];
      expect(header, 'Bearer tok-1');
    });

    test('X-Request-Id is always present', () async {
      final gateway = build((o) async => _json(200, []));
      await gateway.getMarketAssets();
      final id = adapter.requests.single.headers['X-Request-Id'];
      expect(id, isA<String>());
      expect((id as String).length, 32);
    });

    test('no Authorization header without tokens', () async {
      final gateway = build((o) async => _json(200, []));
      await gateway.getMarketAssets();
      expect(adapter.requests.single.headers['Authorization'], isNull);
    });

    test('public auth endpoints skip the Authorization header', () async {
      final gateway = build((o) async => _json(200, _authBody()));
      gateway.setTokens(
        const TokenPair(accessToken: 'tok-1', refreshToken: 'r-1'),
      );
      await gateway.login(email: 'a@b.com', password: 'Secret123');
      expect(adapter.requests.single.headers['Authorization'], isNull);
    });

    test('setTokens notifies the listener', () {
      final gateway = build((o) async => _json(200, []));
      final seen = <TokenPair?>[];
      gateway.setTokenListener(seen.add);
      const pair = TokenPair(accessToken: 'a', refreshToken: 'r');
      gateway.setTokens(pair);
      expect(gateway.tokens, pair);
      gateway.setTokens(null);
      expect(seen, [pair, null]);
      expect(gateway.tokens, isNull);
    });
  });

  group('failure mapping', () {
    Future<Failure> failureFor(
      Future<ResponseBody> Function(RequestOptions) onFetch,
    ) async {
      final gateway = build(onFetch);
      final result = await gateway.getMarketOverview();
      return result.errorOrNull!;
    }

    test('connection errors become NetworkFailure', () async {
      final failure = await failureFor(
        (o) async => throw DioException(
          requestOptions: o,
          type: DioExceptionType.connectionError,
        ),
      );
      expect(failure, isA<NetworkFailure>());
    });

    test('malformed JSON becomes ParseFailure', () async {
      final failure = await failureFor(
        (o) async => ResponseBody.fromString(
          '{not json',
          200,
          headers: {
            'content-type': ['application/json'],
          },
        ),
      );
      expect(failure, isA<ParseFailure>());
    });

    test('503 becomes MaintenanceFailure', () async {
      final failure = await failureFor((o) async => _json(503, null));
      expect(failure, isA<MaintenanceFailure>());
    });

    test('426 becomes UpgradeRequiredFailure', () async {
      final failure = await failureFor((o) async => _json(426, null));
      expect(failure, isA<UpgradeRequiredFailure>());
    });

    test('409 becomes ConflictFailure', () async {
      final failure = await failureFor((o) async => _json(409, null));
      expect(failure, isA<ConflictFailure>());
    });

    test('403 becomes ForbiddenFailure', () async {
      final failure = await failureFor((o) async => _json(403, null));
      expect(failure, isA<ForbiddenFailure>());
    });

    test('404 becomes NotFoundFailure', () async {
      final failure = await failureFor((o) async => _json(404, null));
      expect(failure, isA<NotFoundFailure>());
    });

    test('500 keeps the status code and server message', () async {
      final failure = await failureFor(
        (o) async => _json(500, {
          'error': {'message': 'database exploded'},
        }),
      );
      expect(failure, isA<ServerFailure>());
      final server = failure as ServerFailure;
      expect(server.statusCode, 500);
      expect(server.message, 'database exploded');
    });

    test('429 reads Retry-After', () async {
      final failure = await failureFor(
        (o) async => _json(
          429,
          null,
          headers: {
            'retry-after': ['7'],
          },
        ),
      );
      expect(failure, isA<RateLimitFailure>());
      expect((failure as RateLimitFailure).retryAfter.inSeconds, 7);
    });

    test('FastAPI validation errors become field errors', () async {
      final failure = await failureFor(
        (o) async => _json(422, {
          'detail': [
            {
              'loc': ['body', 'email'],
              'msg': 'value is not a valid email address',
            },
          ],
        }),
      );
      expect(failure, isA<ValidationFailure>());
      final validation = failure as ValidationFailure;
      expect(
        validation.fieldErrors['email'],
        'value is not a valid email address',
      );
    });

    test('field errors also come from error.details.errors', () async {
      final failure = await failureFor(
        (o) async => _json(422, {
          'error': {
            'message': 'Validation failed',
            'details': {
              'errors': [
                {
                  'loc': ['body', 'password'],
                  'msg': 'too short',
                },
              ],
            },
          },
        }),
      );
      final validation = failure as ValidationFailure;
      expect(validation.message, 'Validation failed');
      expect(validation.fieldErrors['password'], 'too short');
    });
  });

  group('downloadFile', () {
    test('requests raw bytes and returns them', () async {
      final gateway = build(
        (o) async => ResponseBody.fromBytes([1, 2, 3], 200),
      );
      final result = await gateway.downloadFile('/research/export/BTC');
      expect(result.valueOrNull, [1, 2, 3]);
      expect(adapter.requests.single.responseType, ResponseType.bytes);
    });
  });

  group('TokenPair', () {
    test('expiresAt is now plus expiresIn', () {
      final before = DateTime.now().toUtc();
      const pair = TokenPair(
        accessToken: 'a',
        refreshToken: 'r',
        expiresIn: 60,
      );
      final expires = pair.expiresAt;
      expect(
        expires.difference(before).inSeconds,
        inInclusiveRange(59, 61),
      );
    });

    test('fromJson defaults token type and lifetime', () {
      final pair = TokenPair.fromJson({
        'access_token': 'a',
        'refresh_token': 'r',
      });
      expect(pair.tokenType, 'bearer');
      expect(pair.expiresIn, 1800);
    });
  });
}
