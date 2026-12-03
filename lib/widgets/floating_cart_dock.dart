import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import 'receipt_dashed_divider.dart';

/// Sticky floating cart dock shown on [KasirScreen] when the cart is non-empty.
class FloatingCartDock extends StatelessWidget {
  const FloatingCartDock({
    super.key,
    required this.totalItems,
    required this.totalAmount,
    required this.onCheckout,
  });

  final int totalItems;
  final int totalAmount;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: ReceiptDashedDivider(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.accentPrimary,
              borderRadius: BorderRadius.circular(AppRadii.dock),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x24111827),
                  blurRadius: 20,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadii.dock),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onCheckout,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shopping_bag_rounded,
                        size: 20,
                        color: colors.onAccent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          layoutBuilder: (currentChild, previousChildren) =>
                              Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  ...previousChildren,
                                  ?currentChild,
                                ],
                              ),
                          child: Column(
                            key: ValueKey('$totalItems-$totalAmount'),
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$totalItems item terpilih',
                                style: AppTextStyles.captionMeta(
                                  colors.onAccent,
                                ),
                              ),
                              Text(
                                formatRupiah(totalAmount),
                                style: AppTextStyles.titleScreen(
                                  colors.onAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: colors.onAccent,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Bayar',
                          style: AppTextStyles.bodyMain(
                            colors.accentPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
