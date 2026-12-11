import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Four-tab POS bottom navigation bar with full-tab active highlight matching POS v4.
class PosBottomNav extends StatelessWidget {
  const PosBottomNav({
    super.key,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderDefault)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              children: List.generate(_destinations.length, (index) {
                final item = _destinations[index];
                final isSelected = index == currentIndex;
                final fgColor = isSelected
                    ? (isDark ? colors.accentPrimary : colors.registerBlue)
                    : colors.textSecondary;

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      label: item.label,
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onChanged(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 60,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colors.accentTint
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Icon(
                                    item.icon,
                                    size: 21,
                                    color: fgColor,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.label,
                                  style: AppTextStyles.captionMeta(
                                    fgColor,
                                    weight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
