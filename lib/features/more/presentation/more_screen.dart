import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;
    final themeMode = ref.watch(themeModeProvider);

    Widget link({
      required IconData icon,
      required String label,
      String? detail,
      Widget? trailing,
      required VoidCallback onTap,
    }) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Icon(icon, size: 19, color: c.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppText.body.copyWith(
                      color: c.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: AppText.captionSmall.copyWith(color: c.textMuted),
                    ),
                ],
              ),
            ),
            ?trailing,
            Icon(Icons.chevron_right, size: 18, color: c.textMuted),
          ],
        ),
      ),
    );

    return AppScaffold(
      title: 'More',
      subtitle: 'All modules, account and appearance',
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (auth.isAdmin) ...[
            AppCard(
              child: InkWell(
                onTap: () => context.push(AppRoutes.admin),
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        size: 22,
                        color: c.accentText,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Admin Console',
                              style: AppText.body.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'System health, sources & jobs, models, users, audit logs',
                              style: AppText.captionSmall.copyWith(
                                color: c.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 18, color: c.textMuted),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: c.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        _initials(user),
                        style: AppText.mono.copyWith(
                          color: c.onPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.displayName ?? 'Guest researcher',
                            style: AppText.cardTitle.copyWith(
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            user?.email ?? 'Not signed in',
                            style: AppText.mono.copyWith(
                              color: c.textMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SecondaryButton(
                      label: 'Settings',
                      compact: true,
                      onPressed: () => context.push(AppRoutes.settings),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Modules',
            child: Column(
              children: [
                link(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Wallets',
                  detail: 'USDT deposits, withdrawals, balances & ledger',
                  onTap: () => context.push(AppRoutes.wallets),
                ),
                const RowDivider(),
                link(
                  icon: Icons.hub_outlined,
                  label: 'On-chain',
                  detail: 'Whale transfers, wallet lookup, clusters',
                  onTap: () => context.push(AppRoutes.onchain),
                ),
                const RowDivider(),
                link(
                  icon: Icons.newspaper_outlined,
                  label: 'Sentiment & News',
                  detail: 'Vibe index, heatmap, classifier, events',
                  onTap: () => context.push(AppRoutes.sentiment),
                ),
                const RowDivider(),
                link(
                  icon: Icons.insights_outlined,
                  label: 'Forecasts',
                  detail: 'Volatility, trajectory, accuracy, signals',
                  onTap: () => context.push(AppRoutes.forecasts),
                ),
                const RowDivider(),
                link(
                  icon: Icons.shield_outlined,
                  label: 'Risk & Contract Analysis',
                  detail: 'Project scores, scans, fraud alerts, blacklist',
                  onTap: () => context.push(AppRoutes.risk),
                ),
                const RowDivider(),
                link(
                  icon: Icons.notifications_outlined,
                  label: 'Alerts',
                  detail: 'Inbox and notification history',
                  trailing:
                      (ref.watch(unreadNotificationsProvider).valueOrNull ??
                              0) >
                          0
                      ? AppBadge(
                          '${ref.watch(unreadNotificationsProvider).valueOrNull}',
                          tone: AppBadgeTone.danger,
                        )
                      : null,
                  onTap: () => context.push(AppRoutes.alerts),
                ),
                const RowDivider(),
                link(
                  icon: Icons.settings_outlined,
                  label: 'Account & Settings',
                  detail: 'Profile, MFA, API keys, sessions, audit',
                  onTap: () => context.push(AppRoutes.settings),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'Appearance',
            child: Row(
              children: [
                for (final (mode, label) in [
                  (ThemeMode.system, 'System'),
                  (ThemeMode.dark, 'Dark'),
                  (ThemeMode.light, 'Light'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: MiniPill(
                      label: label,
                      selected: themeMode == mode,
                      onTap: () => ref
                          .read(themeModeProvider.notifier)
                          .setThemeMode(mode),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Sign Out',
            icon: Icons.logout,
            danger: true,
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).logout();
              if (context.mounted) context.go(AppRoutes.signIn);
            },
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              style: AppText.captionSmall.copyWith(color: c.textMuted),
              children: [
                brandTextSpan(
                  context,
                  style: AppText.captionSmall.copyWith(color: c.textMuted),
                ),
                const TextSpan(
                  text: ' · Cryptocurrency Research & Risk Monitoring',
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          Text(
            'Analytical outputs and simulated paper trades are for research '
            'purposes only.',
            textAlign: TextAlign.center,
            style: AppText.captionSmall.copyWith(
              color: c.textMuted,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  static String _initials(UserPublic? user) {
    final source = (user?.fullName ?? user?.email ?? 'QC')
        .split(RegExp(r'[\s@._-]+'))
        .where((p) => p.isNotEmpty)
        .take(2);
    final text = source.map((p) => p[0].toUpperCase()).join();
    return text.isEmpty ? 'QC' : text;
  }
}
