import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

enum AppTab { home, markets, trade, research, more }

extension AppTabX on AppTab {
  String get label => switch (this) {
    AppTab.home => 'Home',
    AppTab.markets => 'Markets',
    AppTab.trade => 'Trade',
    AppTab.research => 'Research',
    AppTab.more => 'More',
  };

  IconData get icon => switch (this) {
    AppTab.home => Icons.home_outlined,
    AppTab.markets => Icons.show_chart,
    AppTab.trade => Icons.swap_horiz,
    AppTab.research => Icons.psychology_outlined,
    AppTab.more => Icons.menu,
  };

  IconData get activeIcon => switch (this) {
    AppTab.home => Icons.home,
    AppTab.markets => Icons.candlestick_chart,
    AppTab.trade => Icons.swap_horiz,
    AppTab.research => Icons.psychology,
    AppTab.more => Icons.menu_open,
  };
}

/// Five-item bottom navigation: Home · Markets · Trade · Research · More.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    required this.currentTab,
    required this.onSelect,
    this.unreadAlertsCount = 0,
    super.key,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onSelect;
  final int unreadAlertsCount;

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
          child: Row(
            children: [
              for (final tab in AppTab.values)
                Expanded(
                  child: _NavItem(
                    tab: tab,
                    selected: tab == currentTab,
                    badgeCount: tab == AppTab.more ? unreadAlertsCount : 0,
                    onTap: () => onSelect(tab),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  final AppTab tab;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = selected ? c.onPrimary : c.textSecondary;
    final badgeText = badgeCount > 99 ? '99+' : '$badgeCount';
    final semanticsLabel = badgeCount > 0
        ? '${tab.label} tab, $badgeCount unread alerts'
        : '${tab.label} tab';

    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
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
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        selected ? tab.activeIcon : tab.icon,
                        size: 19,
                        color: fg,
                      ),
                      if (badgeCount > 0)
                        Positioned(
                          top: -4,
                          right: -8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: c.negative,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              badgeText,
                              style: AppText.kicker.copyWith(
                                color: c.onPrimary,
                                fontSize: 8,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tab.label,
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
