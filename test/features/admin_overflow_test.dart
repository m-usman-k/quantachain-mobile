import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/backend/backend_gateway.dart';
import 'package:quantachain/core/theme/app_theme.dart';
import 'package:quantachain/features/admin/presentation/admin_audit_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_health_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_models_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_sources_screen.dart';
import 'package:quantachain/features/admin/presentation/admin_users_screen.dart';
import 'package:quantachain/features/auth/data/token_storage.dart';
import 'package:quantachain/features/auth/presentation/auth_controller.dart';

class _AdminAuthController extends AuthController {
  _AdminAuthController(super.gateway, super.storage) {
    state = AuthState(
      status: AuthStatus.signedIn,
      isLoading: false,
      user: UserPublic(
        id: 'admin-demo',
        email: 'admin@quantachain.app',
        fullName: 'Demo Administrator',
        role: 'admin',
        isVerified: true,
        mfaEnabled: true,
        createdAt: DateTime.utc(2025, 12, 1),
      ),
    );
  }
}

void main() {
  final screens = <String, Widget>{
    'Admin health': const AdminHealthScreen(),
    'Admin sources': const AdminSourcesScreen(),
    'Admin models': const AdminModelsScreen(),
    'Admin users': const AdminUsersScreen(),
    'Admin audit': const AdminAuditScreen(),
  };

  for (final theme in ['dark', 'light']) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} has no overflow ($theme, 360x640 @1.3x)', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final gateway = MockBackendGateway();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              backendGatewayProvider.overrideWithValue(gateway),
              authControllerProvider.overrideWith(
                (ref) => _AdminAuthController(gateway, TokenStorage()),
              ),
            ],
            child: MaterialApp(
              theme: theme == 'dark' ? AppTheme.dark() : AppTheme.light(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  size: const Size(360, 640),
                  textScaler: const TextScaler.linear(1.3),
                ),
                child: child!,
              ),
              home: entry.value,
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(seconds: 1));

        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  }
}
