import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';

/// Sticky POS v4 action-green checkout CTA dock shown on [KasirScreen].
class FloatingCartDock extends StatelessWidget {
  const FloatingCartDock({
    super.key,
    required this.totalItems,
    required this.totalAmount,
    required this.onCheckout,
    this.showAmount = true,
  });

  final int totalItems;
  final int totalAmount;
  final VoidCallback onCheckout;
  final bool showAmount;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.borderDefault)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Material(
          color: colors.actionGreen,
          borderRadius: BorderRadius.circular(AppRadii.card),
          clipBehavior: Clip.antiAlias,
          elevation: 2,
          shadowColor: const Color(0x22000000),
          child: InkWell(
            onTap: onCheckout,
            child: SizedBox(
              height: 54,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(
                      Icons.payments_rounded,
                      size: 20,
                      color: colors.onActionGreen,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            'Bayar',
                            style: AppTextStyles.titleCard(
                              colors.onActionGreen,
                            ).copyWith(fontWeight: FontWeight.w700),
                          ),
                          if (showAmount) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                formatRupiah(totalAmount),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodyPrice(
                                  colors.onActionGreen,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.onActionGreen.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$totalItems pcs',
                        style: AppTextStyles.captionMeta(
                          colors.onActionGreen,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: colors.onActionGreen,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
