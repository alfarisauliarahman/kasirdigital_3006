import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/pos_bottom_nav.dart';
import 'history_screen.dart';
import 'kasir_screen.dart';
import 'katalog_screen.dart';
import 'settings_screen.dart';

/// Four-tab responsive POS shell (BottomNav on mobile, Topbar on tablet >= 840dp).
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet = constraints.maxWidth >= 840;
        final stack = IndexedStack(
          index: _currentIndex,
          children: [
            KasirScreen(onOpenCatalog: () => _switchTab(1)),
            KatalogScreen(onOpenKasir: () => _switchTab(0)),
            const HistoryScreen(),
            const SettingsScreen(),
          ],
        );

        if (isTablet) {
          return Scaffold(
            body: Column(
              children: [
                _TabletPosTopbar(
                  currentIndex: _currentIndex,
                  onChanged: _switchTab,
                ),
                Expanded(child: stack),
              ],
            ),
          );
        }

        return Scaffold(
          body: stack,
          bottomNavigationBar: PosBottomNav(
            currentIndex: _currentIndex,
            onChanged: _switchTab,
          ),
        );
      },
    );
  }
}

class _TabletPosTopbar extends StatelessWidget {
  const _TabletPosTopbar({
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  static const List<({String label, IconData icon})> _destinations = [
    (label: 'Kasir', icon: Icons.point_of_sale_rounded),
    (label: 'Katalog', icon: Icons.inventory_2_rounded),
    (label: 'Riwayat', icon: Icons.receipt_long_rounded),
    (label: 'Profil', icon: Icons.person_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final storeName = context.select<SettingsProvider, String>(
      (s) => s.storeName,
    );

    return DecoratedBox(
      key: const ValueKey('tablet_pos_topbar'),
      decoration: BoxDecoration(color: colors.registerBlue),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: colors.registerChip,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.point_of_sale_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              storeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodyMain(
                                Colors.white,
                                weight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Register 01 · POS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.captionMeta(
                                colors.registerSubtext,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: colors.registerChip,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: colors.actionGreen,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Online',
                        style: AppTextStyles.captionMeta(
                          Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                for (var i = 0; i < _destinations.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  _TopbarNavButton(
                    label: _destinations[i].label,
                    icon: _destinations[i].icon,
                    selected: i == currentIndex,
                    isDark: isDark,
                    onTap: () => onChanged(i),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopbarNavButton extends StatelessWidget {
  const _TopbarNavButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final bg = selected
        ? (isDark ? colors.accentPrimary : Colors.white)
        : colors.registerChip;
    final fg = selected
        ? (isDark ? colors.onAccent : colors.registerBlue)
        : Colors.white;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 34,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: AppTextStyles.captionMeta(
                    fg,
                    weight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
