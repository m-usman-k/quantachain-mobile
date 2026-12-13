import 'package:flutter_test/flutter_test.dart';
import 'package:quantachain/core/router/app_router.dart';
import 'package:quantachain/core/widgets/app_bottom_nav.dart';

void main() {
  group('AppRoutes', () {
    test('locations are unique and start with a slash', () {
      final locations = [
        AppRoutes.home,
        AppRoutes.markets,
        AppRoutes.trade,
        AppRoutes.research,
        AppRoutes.more,
        AppRoutes.onchain,
        AppRoutes.sentiment,
        AppRoutes.forecasts,
        AppRoutes.risk,
        AppRoutes.settings,
        AppRoutes.alerts,
        AppRoutes.admin,
        AppRoutes.adminSources,
        AppRoutes.adminModels,
        AppRoutes.adminUsers,
        AppRoutes.adminAudit,
        AppRoutes.signIn,
        AppRoutes.register,
        AppRoutes.recover,
        AppRoutes.reset,
      ];
      expect(locations.toSet(), hasLength(locations.length));
      for (final location in locations) {
        expect(location, startsWith('/'));
      }
    });
  });

  group('tabForLocation', () {
    test('maps each primary tab', () {
      expect(tabForLocation(AppRoutes.home), AppTab.home);
      expect(tabForLocation(AppRoutes.markets), AppTab.markets);
      expect(tabForLocation(AppRoutes.trade), AppTab.trade);
      expect(tabForLocation(AppRoutes.research), AppTab.research);
      expect(tabForLocation(AppRoutes.more), AppTab.more);
    });

    test('detail screens highlight their parent tab', () {
      expect(tabForLocation('${AppRoutes.markets}/BTC'), AppTab.markets);
      expect(tabForLocation('${AppRoutes.trade}/orders'), AppTab.trade);
      expect(tabForLocation('${AppRoutes.research}/chat'), AppTab.research);
    });

    test('secondary screens fall under More', () {
      expect(tabForLocation(AppRoutes.settings), AppTab.more);
      expect(tabForLocation(AppRoutes.alerts), AppTab.more);
      expect(tabForLocation(AppRoutes.admin), AppTab.more);
      expect(tabForLocation(AppRoutes.signIn), AppTab.more);
      expect(tabForLocation('/unknown'), AppTab.more);
    });
  });
}
