import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';

/// Admin console shell: role guard plus the console navigation.
/// Mirrors the website's `AdminShell` (Health · Sources & Jobs ·
/// Models & Policies · Users · Audit & Logs).
class AdminShell extends ConsumerWidget {
  const AdminShell({
    required this.title,
    required this.child,
    this.subtitle,
    this.current = 'health',
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final String current;

  static const nav = [
    ('health', 'Health', '/admin'),
    ('sources', 'Sources & Jobs', '/admin/sources'),
    ('models', 'Models & Policies', '/admin/models'),
    ('users', 'Users', '/admin/users'),
    ('withdrawals', 'Withdrawals', '/admin/withdrawals'),
    ('tests', 'Tests', '/admin/tests'),
    ('audit', 'Audit & Logs', '/admin/audit'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);

    if (auth.isLoading) {
      return const AppScaffold(
        title: 'Admin Console',
        body: DataStateView(
          state: DataStateKind.loading,
          title: 'Verifying administrator session…',
        ),
      );
    }

    if (auth.user == null || !auth.isAdmin) {
      return AppScaffold(
        title: 'Admin Console',
        titleLeading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back, color: c.textPrimary),
        ),
        body: AppCard(
          title: 'Administrator Access Required',
          subtitle: 'Server-enforced Role-Based Access Control',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.lock_outline, color: c.negative, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This console is restricted to authenticated '
                      'administrators with MFA verified. Ordinary user accounts '
                      'cannot access administrative controls.',
                      style: AppText.caption.copyWith(
                        color: c.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Sign in as Admin',
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).logout();
                  if (context.mounted) context.go(AppRoutes.signIn);
                },
              ),
              const SizedBox(height: 8),
              SecondaryButton(
                label: 'Return to Dashboard',
                onPressed: () => context.go(AppRoutes.home),
              ),
            ],
          ),
        ),
      );
    }

    return AppScaffold(
      title: 'Admin Console',
      subtitle: 'Operations, users and security',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () =>
            context.canPop() ? context.pop() : context.go(AppRoutes.more),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      bottomNav: _AdminBottomNav(current: current),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              title,
              style: AppText.heroDisplay.copyWith(
                fontSize: 20,
                color: c.textPrimary,
              ),
            ),
          ),
          if (subtitle != null)
            Text(subtitle!, style: AppText.kicker.copyWith(color: c.textMuted)),
          const SizedBox(height: 4),
          Divider(color: c.border),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _AdminBottomNav extends StatelessWidget {
  const _AdminBottomNav({required this.current});

  final String current;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkTheme;
    return Container(
      decoration: BoxDecoration(
        color: c.rail,
        border: Border(top: BorderSide(color: c.border)),
        gradient: isDark ? AppGradients.rail : null,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (id, _, path) in AdminShell.nav)
                  SizedBox(
                    width: 72,
                    child: _AdminNavItem(
                      icon: _iconFor(id),
                      label: _shortLabel(id),
                      selected: current == id,
                      onTap: () {
                        if (current != id) context.go(path);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _iconFor(String id) => switch (id) {
    'health' => Icons.monitor_heart_outlined,
    'sources' => Icons.dns_outlined,
    'models' => Icons.memory,
    'users' => Icons.group_outlined,
    'withdrawals' => Icons.account_balance_wallet_outlined,
    'tests' => Icons.science_outlined,
    _ => Icons.policy_outlined,
  };

  static String _shortLabel(String id) => switch (id) {
    'health' => 'Health',
    'sources' => 'Sources',
    'models' => 'Models',
    'users' => 'Users',
    'withdrawals' => 'Wallets',
    'tests' => 'Tests',
    _ => 'Audit',
  };
}

class _AdminNavItem extends StatelessWidget {
  const _AdminNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onPrimary : c.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label admin tab',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: selected ? c.primary : AppExtraColors.transparent,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 19, color: fg),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    style: AppText.captionSmall.copyWith(
                      color: fg,
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
