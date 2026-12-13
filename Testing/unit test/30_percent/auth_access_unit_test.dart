import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';

void main() {
  group('Module 1: Authentication & Access Control — Unit Tests', () {
    test('BackendConfig points to live FastAPI server', () {
      expect(BackendConfig.restBaseUrl, 'https://16.16.208.80.nip.io');
      expect(BackendConfig.wsBaseUrl, 'wss://16.16.208.80.nip.io');
      expect(BackendConfig.apiVersion, '/api/v1');
      expect(BackendConfig.apiBaseUrl, 'https://16.16.208.80.nip.io/api/v1');
      expect(BackendConfig.backendOrigin, 'https://16.16.208.80.nip.io');
    });

    test('Endpoints encode session and API key IDs safely', () {
      expect(Endpoints.login, '/auth/login');
      expect(Endpoints.register, '/auth/register');
      expect(Endpoints.kycStatus, '/auth/kyc/status');
      expect(Endpoints.kycSubmit, '/auth/kyc/submit');
      expect(Endpoints.apiKey('k/2'), '/auth/api-keys/k%2F2');
      expect(Endpoints.session('s/1'), '/auth/sessions/s%2F1');
    });

    test('UserPublic parses role, displayName, and KYC approval state', () {
      final adminUser = UserPublic.fromJson(const {
        'id': 'u-1',
        'email': 'admin@quantachain.app',
        'full_name': 'System Admin',
        'role': 'admin',
        'is_active': true,
        'is_verified': true,
        'kyc_status': 'approved',
        'mfa_enabled': true,
        'created_at': '2026-12-01T00:00:00Z',
      });
      expect(adminUser.isAdmin, isTrue);
      expect(adminUser.isKycApproved, isTrue);
      expect(adminUser.displayName, 'System Admin');

      final basicUser = UserPublic.fromJson(const {
        'id': 'u-2',
        'email': 'trader@quantachain.app',
        'role': 'user',
        'kyc_status': 'pending',
        'created_at': '2026-12-01T00:00:00Z',
      });
      expect(basicUser.isAdmin, isFalse);
      expect(basicUser.isKycApproved, isFalse);
      expect(basicUser.displayName, 'trader');
    });

    test('KycSubmitInput serializes snake_case payload accurately', () {
      const input = KycSubmitInput(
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
      );
      final json = input.toJson();
      expect(json['legal_full_name'], 'Ali Khan');
      expect(json['id_type'], 'passport');
      expect(json['source_of_funds'], 'Salary');
      expect(json.containsKey('id_back_data'), isFalse);
    });

    test('KycStatusResponse parses nested latest_submission', () {
      final status = KycStatusResponse.fromJson(const {
        'kyc_status': 'rejected',
        'latest_submission': {
          'id': 'kyc-99',
          'status': 'rejected',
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
          'submitted_at': '2026-12-10T10:00:00Z',
          'rejection_reason': 'Document blurry',
        },
      });
      expect(status.kycStatus, 'rejected');
      expect(status.latestSubmission?.rejectionReason, 'Document blurry');
    });
  });
}
