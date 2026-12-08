import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/sale_transaction.dart';
import '../providers/history_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/receipt_dashed_divider.dart';
import '../widgets/responsive_center.dart';
import 'receipt_screen.dart';

/// Daily sales history & revenue tab matching Figma `06a Riwayat` and `06c`.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _pickDate(BuildContext context, HistoryProvider history) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: history.selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) {
      await history.loadForDate(picked);
    }
  }

  void _shiftDay(HistoryProvider history, int deltaDays) {
    final next = DateTime(
      history.selectedDate.year,
      history.selectedDate.month,
      history.selectedDate.day + deltaDays,
    );
    history.loadForDate(next);
  }

  void _openReceipt(BuildContext context, SaleTransaction sale) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ReceiptScreen(transaction: sale)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final history = context.watch<HistoryProvider>();

    return Scaffold(
      body: SafeArea(
        child: ResponsiveCenter(
          maxWidth: 720,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Riwayat Penjualan',
                            style: AppTextStyles.titleScreen(
                              colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Catatan transaksi lokal tersimpan di SQLite',
                            style: AppTextStyles.captionMeta(
                              colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!history.isSelectedToday) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        key: const ValueKey('history_today_button'),
                        onPressed: () => history.loadForDate(DateTime.now()),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        child: const Text('Hari Ini'),
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: colors.borderDefault),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Hari sebelumnya',
                      onPressed: () => _shiftDay(history, -1),
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        size: 22,
                        color: colors.textPrimary,
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: () => _pickDate(context, history),
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 16,
                                color: colors.accentPrimary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                IndonesianDateFormatter.formatDate(
                                  history.selectedDate,
                                ),
                                style: AppTextStyles.bodyMain(
                                  colors.textPrimary,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hari berikutnya',
                      onPressed: () => _shiftDay(history, 1),
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        size: 22,
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (history.sales.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: colors.borderDefault),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Omzet Tanggal Dipilih',
                        style: AppTextStyles.captionMeta(
                          colors.textSecondary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatRupiah(history.dailyRevenue),
                        style: AppTextStyles.displayTotal(colors.accentPrimary),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${history.sales.length} transaksi selesai',
                        style: AppTextStyles.captionMeta(colors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      const ReceiptDashedDivider(),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total Item Terjual',
                                  style: AppTextStyles.captionMeta(
                                    colors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${history.totalItemsSold} item',
                                  style: AppTextStyles.bodyPrice(
                                    colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Rata-rata / Struk',
                                  style: AppTextStyles.captionMeta(
                                    colors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formatRupiah(
                                    history.averageTransactionAmount,
                                  ),
                                  style: AppTextStyles.bodyPrice(
                                    colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Expanded(child: _buildBody(context, colors, history)),
          ],
        ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppColors colors,
    HistoryProvider history,
  ) {
    if (history.isLoading && history.sales.isEmpty) {
      return const EmptyStateView(
        icon: Icons.receipt_long_rounded,
        title: 'Memuat riwayat penjualan...',
        description: 'Mengambil daftar transaksi tanggal yang dipilih.',
        isLoading: true,
      );
    }

    if (history.errorMessage != null && history.sales.isEmpty) {
      return EmptyStateView(
        icon: Icons.error_outline_rounded,
        title: 'Gagal memuat riwayat',
        description: history.errorMessage!,
        isError: true,
        actionLabel: 'Coba Lagi',
        onAction: () => history.loadForDate(history.selectedDate),
      );
    }

    if (history.sales.isEmpty) {
      return EmptyStateView(
        icon: Icons.receipt_long_rounded,
        title: 'Belum ada transaksi',
        description:
            'Tidak ada transaksi selesai pada ${IndonesianDateFormatter.formatDate(history.selectedDate)}. Selesaikan pembayaran di halaman Kasir untuk mencatat struk.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      itemCount: history.sales.length,
      separatorBuilder: (_, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final sale = history.sales[index];
        final totalItemCount = sale.items.fold<int>(
          0,
          (sum, item) => sum + item.quantity,
        );

        return Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
            side: BorderSide(color: colors.borderDefault),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => _openReceipt(context, sale),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sale.receiptNumber,
                          style: AppTextStyles.bodyMain(
                            colors.textPrimary,
                            weight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${IndonesianDateFormatter.formatTime(sale.createdAt)} | $totalItemCount item',
                          style: AppTextStyles.captionMeta(
                            colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatRupiah(sale.total),
                    style: AppTextStyles.bodyPrice(colors.accentPrimary),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
