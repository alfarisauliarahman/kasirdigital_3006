import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/sale_transaction.dart';
import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';
import '../widgets/circular_icon_button.dart';
import '../widgets/receipt_dashed_divider.dart';
import '../widgets/receipt_share_helper.dart';
import '../widgets/responsive_center.dart';

/// Immutable thermal receipt view matching POS v4 (`05 Struk Minimarket`).
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.transaction});

  final SaleTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final storeName = context.select<SettingsProvider, String>(
      (s) => s.storeName,
    );

    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              MediaQuery.paddingOf(context).top + 8,
              16,
              14,
            ),
            decoration: BoxDecoration(
              color: colors.registerBlue,
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                const CircularBackButton(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Struk Transaksi',
                        style: AppTextStyles.titleScreen(Colors.white),
                      ),
                      Text(
                        'Status: Lunas · Pembayaran Selesai',
                        style: AppTextStyles.captionMeta(colors.registerSubtext),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: ResponsiveCenter(
                maxWidth: 520,
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: colors.borderDefault),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: colors.actionGreenSoft,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: 34,
                              color: colors.actionGreen,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Pembayaran Berhasil',
                            style: AppTextStyles.titleScreen(
                              colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$storeName | ${transaction.receiptNumber}',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMain(colors.textSecondary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${IndonesianDateFormatter.formatDateTime(transaction.createdAt)} (Snapshot SQLite)',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.captionMeta(
                              colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const ReceiptDashedDivider(),
                      const SizedBox(height: 14),
                      for (var i = 0; i < transaction.items.length; i++) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    transaction.items[i].nameSnapshot,
                                    style: AppTextStyles.bodyMain(
                                      colors.textPrimary,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${transaction.items[i].quantity} ${transaction.items[i].unitLabelSnapshot} x ${formatRupiah(transaction.items[i].unitPrice)}',
                                    style: AppTextStyles.captionMeta(
                                      colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              formatRupiah(transaction.items[i].subtotal),
                              style: AppTextStyles.bodyPrice(
                                colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (i < transaction.items.length - 1)
                          const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 14),
                      const ReceiptDashedDivider(),
                      const SizedBox(height: 12),
                      _SummaryRow(
                        label: 'Total Belanja',
                        value: formatRupiah(transaction.total),
                        valueStyle: AppTextStyles.titleCard(colors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      _SummaryRow(
                        label: 'Tunai Diterima',
                        value: formatRupiah(transaction.amountPaid),
                        valueStyle: AppTextStyles.bodyPrice(colors.textPrimary),
                      ),
                      const SizedBox(height: 6),
                      _SummaryRow(
                        label: 'Kembalian',
                        labelStyle: AppTextStyles.bodyMain(
                          colors.actionGreenText,
                          weight: FontWeight.w700,
                        ),
                        value: formatRupiah(transaction.changeAmount),
                        valueStyle: AppTextStyles.bodyPrice(
                          colors.actionGreenText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: ResponsiveCenter(
                maxWidth: 520,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('receipt_copy_button'),
                      onPressed: () => copyReceiptToClipboard(
                        context,
                        transaction: transaction,
                        storeName: storeName,
                      ),
                      icon: const Icon(Icons.content_copy_rounded, size: 17),
                      label: const Text('Salin Struk'),
                      style: OutlinedButton.styleFrom(
                        backgroundColor: colors.accentTint,
                        foregroundColor: colors.accentTintText,
                        side: BorderSide.none,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      key: const ValueKey('receipt_done_button'),
                      onPressed: () {
                        Navigator.of(context).popUntil((route) => route.isFirst);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.registerBlue,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Selesai, Kembali ke Kasir'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    required this.valueStyle,
    this.labelStyle,
  });

  final String label;
  final String value;
  final TextStyle valueStyle;
  final TextStyle? labelStyle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labelStyle ?? AppTextStyles.bodyMain(colors.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Text(value, style: valueStyle),
      ],
    );
  }
}
