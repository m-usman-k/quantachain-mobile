import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_controller.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/alerts/presentation/alerts_screen.dart';
import '../../features/admin/presentation/admin_audit_screen.dart';
import '../../features/admin/presentation/admin_health_screen.dart';
import '../../features/admin/presentation/admin_models_screen.dart';
import '../../features/admin/presentation/admin_sources_screen.dart';
import '../../features/admin/presentation/admin_tests_screen.dart';
import '../../features/admin/presentation/admin_users_screen.dart';
import '../../features/admin/presentation/admin_withdrawals_screen.dart';
import '../../features/forecasts/presentation/forecasts_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/markets/presentation/markets_screen.dart';
import '../../features/more/presentation/more_screen.dart';
import '../../features/onchain/presentation/onchain_screen.dart';
import '../../features/research/presentation/research_screen.dart';
import '../../features/risk/presentation/risk_screen.dart';
import '../../features/sentiment/presentation/sentiment_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/trade/presentation/trade_screen.dart';
import '../../features/wallets/presentation/wallets_screen.dart';
import '../widgets/app_bottom_nav.dart';

class AppRoutes {
  const AppRoutes._();

  static const String home = '/';
  static const String markets = '/markets';
  static const String trade = '/trade';
  static const String research = '/research';
  static const String more = '/more';

  static const String onchain = '/onchain';
  static const String sentiment = '/sentiment';
  static const String forecasts = '/forecasts';
  static const String risk = '/risk';
  static const String settings = '/settings';
  static const String alerts = '/alerts';
  static const String wallets = '/wallets';

  static const String admin = '/admin';
  static const String adminSources = '/admin/sources';
  static const String adminModels = '/admin/models';
  static const String adminUsers = '/admin/users';
  static const String adminAudit = '/admin/audit';
  static const String adminWithdrawals = '/admin/withdrawals';
  static const String adminTests = '/admin/tests';

  static const String signIn = '/auth/login';
  static const String register = '/auth/register';
  static const String recover = '/auth/forgot-password';
  static const String reset = '/auth/reset';
}

/// Maps a location to the bottom-nav tab that owns it (detail screens
/// highlight their parent tab).
AppTab tabForLocation(String location) {
  if (location.startsWith(AppRoutes.markets)) return AppTab.markets;
  if (location.startsWith(AppRoutes.trade)) return AppTab.trade;
  if (location.startsWith(AppRoutes.research)) return AppTab.research;
  if (location == AppRoutes.home) return AppTab.home;
  return AppTab.more;
}

class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(Ref ref) {
    _sub = ref.listen<AuthState>(authControllerProvider, (prev, next) {
      if (prev?.status != next.status || prev?.isLoading != next.isLoading) {
        notifyListeners();
      }
    });
  }

  late final ProviderSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: AppRoutes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      if (auth.isLoading) return null;
      final location = state.uri.path;
      final isAuthRoute = location.startsWith('/auth/');
      if (!auth.isSignedIn && !isAuthRoute) return AppRoutes.signIn;
      if (auth.isSignedIn && isAuthRoute) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.signIn,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: AppRoutes.register,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.recover,
        builder: (context, state) => const AccountRecoveryScreen(),
      ),
      GoRoute(
        path: AppRoutes.reset,
        builder: (context, state) => AccountRecoveryScreen(
          initialToken: state.uri.queryParameters['token'],
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShellScreen(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.markets,
                builder: (context, state) => const MarketsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.trade,
                builder: (context, state) => const TradeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.research,
                builder: (context, state) => const ResearchScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.more,
                builder: (context, state) => const MoreScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.onchain,
        builder: (context, state) => const OnchainScreen(),
      ),
      GoRoute(
        path: AppRoutes.sentiment,
        builder: (context, state) => const SentimentScreen(),
      ),
      GoRoute(
        path: AppRoutes.forecasts,
        builder: (context, state) => const ForecastsScreen(),
      ),
      GoRoute(
        path: AppRoutes.risk,
        builder: (context, state) => const RiskScreen(),
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) =>
            SettingsScreen(initialTab: state.uri.queryParameters['tab']),
      ),
      GoRoute(
        path: AppRoutes.alerts,
        builder: (context, state) => const AlertsScreen(),
      ),
      GoRoute(
        path: AppRoutes.wallets,
        builder: (context, state) => const WalletsScreen(),
      ),
      GoRoute(
        path: AppRoutes.admin,
        builder: (context, state) => const AdminHealthScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminSources,
        builder: (context, state) => const AdminSourcesScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminModels,
        builder: (context, state) => const AdminModelsScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminUsers,
        builder: (context, state) => const AdminUsersScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminAudit,
        builder: (context, state) => const AdminAuditScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminWithdrawals,
        builder: (context, state) => const AdminWithdrawalsScreen(),
      ),
      GoRoute(
        path: AppRoutes.adminTests,
        builder: (context, state) => const AdminTestsScreen(),
      ),
    ],
  );
});

/// Hosts the persistent bottom navigation around the five tab branches.
class MainShellScreen extends ConsumerWidget {
  const MainShellScreen({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentTab: AppTab.values[navigationShell.currentIndex],
        onSelect: (tab) => navigationShell.goBranch(
          tab.index,
          initialLocation: tab.index == navigationShell.currentIndex,
        ),
      ),
    );
  }
}
