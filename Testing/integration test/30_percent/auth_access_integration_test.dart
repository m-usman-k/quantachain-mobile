import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

class _AuthAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final path = options.path.replaceFirst('/api/v1', '');
    if (options.method == 'POST' && path == '/auth/register') {
      return _json(201, _authPayload());
    }
    if (options.method == 'POST' && path == '/auth/login') {
      return _json(200, _authPayload());
    }
    if (options.method == 'GET' && path == '/auth/me') {
      return _json(200, _userJson());
    }
    if (options.method == 'GET' && path == '/auth/kyc/status') {
      return _json(200, {'kyc_status': 'not_submitted', 'latest_submission': null});
    }
    if (options.method == 'POST' && path == '/auth/kyc/submit') {
      return _json(201, {
        'id': 'kyc-10',
        'status': 'pending',
        'legal_full_name': 'Ali Khan',
        'date_of_birth': '1999-05-20',
        'nationality': 'PK',
        'country_of_residence': 'PK',
        'address_line': '10 Islamabad Way',
        'city': 'Islamabad',
        'postal_code': '44000',
        'id_type': 'passport',
        'id_number': 'PA998877',
        'source_of_funds': 'Salary',
        'submitted_at': '2026-12-13T10:00:00Z',
      });
    }
    if (options.method == 'POST' && path == '/auth/logout') {
      return _json(204, null);
    }
    return _json(404, {'detail': 'unmocked $path'});
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(int status, Object? body) => ResponseBody.fromString(
  body == null ? '' : jsonEncode(body),
  status,
  headers: const {
    'content-type': ['application/json'],
  },
);

Map<String, dynamic> _userJson() => const {
  'id': 'u-1',
  'email': 'ali@quantachain.app',
  'full_name': 'Ali Khan',
  'role': 'user',
  'is_active': true,
  'is_verified': true,
  'kyc_status': 'not_submitted',
  'mfa_enabled': false,
  'created_at': '2026-12-13T10:00:00Z',
};

Map<String, dynamic> _authPayload() => {
  'mfa_required': false,
  'tokens': {
    'access_token': 'acc-1',
    'refresh_token': 'ref-1',
    'token_type': 'bearer',
    'expires_in': 1800,
  },
  'user': _userJson(),
};

void main() {
  group('Module 1: Authentication & Access Control — Integration Tests', () {
    test('HttpBackendGateway executes register -> login -> me -> KYC -> logout', () async {
      final adapter = _AuthAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local/api/v1'))
        ..httpClientAdapter = adapter;
      final gw = HttpBackendGateway(
        dio: dio,
        refreshDio: dio,
      );

      final reg = (await gw.register(
        email: 'ali@quantachain.app',
        password: 'Password123!',
        fullName: 'Ali Khan',
      )).valueOrNull!;
      expect(reg.tokens?.accessToken, 'acc-1');

      final login = (await gw.login(
        email: 'ali@quantachain.app',
        password: 'Password123!',
      )).valueOrNull!;
      gw.setTokens(login.tokens);

      final me = (await gw.getMe()).valueOrNull!;
      expect(me.email, 'ali@quantachain.app');

      final kyc0 = (await gw.getKycStatus()).valueOrNull!;
      expect(kyc0.kycStatus, 'not_submitted');

      final kyc1 = (await gw.submitKyc(
        const KycSubmitInput(
          legalFullName: 'Ali Khan',
          dateOfBirth: '1999-05-20',
          nationality: 'PK',
          countryOfResidence: 'PK',
          addressLine: '10 Islamabad Way',
          city: 'Islamabad',
          postalCode: '44000',
          idType: 'passport',
          idNumber: 'PA998877',
          idFrontData: 'data:text/plain;base64,front_payload',
          selfieData: 'data:text/plain;base64,selfie_payload',
          sourceOfFunds: 'Salary',
        ),
      )).valueOrNull!;
      expect(kyc1.status, 'pending');

      final out = await gw.logout();
      expect(out.isSuccess, isTrue);
      gw.dispose();
    });
  });
}
