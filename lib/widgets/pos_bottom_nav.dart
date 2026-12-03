import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Four-tab POS bottom navigation bar with active `rounded 14px` pill indicator.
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderDefault)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: List.generate(_destinations.length, (index) {
              final item = _destinations[index];
              final isSelected = index == currentIndex;
              final fgColor = isSelected
                  ? colors.accentPrimary
                  : colors.textSecondary;

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  label: item.label,
                  child: InkWell(
                    onTap: () => onChanged(index),
                    child: SizedBox(
                      height: 60,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 28,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? colors.accentTint
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(
                                AppRadii.navPill,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(item.icon, size: 20, color: fgColor),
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
              );
            }),
          ),
        ),
      ),
    );
  }
}
