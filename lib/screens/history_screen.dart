import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/sale_transaction.dart';
import '../providers/history_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/receipt_dashed_divider.dart';
import '../widgets/receipt_share_helper.dart';
import 'receipt_screen.dart';

/// Daily sales history & revenue tab matching POS v4 mobile (`06`) & tablet (`T5`).
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int? _selectedSaleId;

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
    final storeName = context.select<SettingsProvider, String>(
      (s) => s.storeName,
    );

    final selectedSale = history.sales.isEmpty
        ? null
        : history.sales.firstWhere(
            (s) => s.id == _selectedSaleId,
            orElse: () => history.sales.first,
          );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 840;
            if (isTablet) {
              return Padding(
                key: const ValueKey('history_tablet_split_layout'),
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeaderRow(colors, history, horizontalPad: 2),
                          _buildDateNavigator(
                            context,
                            colors,
                            history,
                            horizontalPad: 2,
                          ),
                          if (history.sales.isNotEmpty)
                            _buildBlueOmzetCard(
                              colors,
                              history,
                              horizontalPad: 2,
                            ),
                          Expanded(
                            child: _buildSalesList(
                              context,
                              colors,
                              history,
                              selectedId: selectedSale?.id,
                              onSelect: (sale) {
                                setState(() => _selectedSaleId = sale.id);
                              },
                              horizontalPad: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    SizedBox(
                      width: 364,
                      child: _buildTabletDetailPane(
                        context,
                        colors,
                        storeName,
                        selectedSale,
                      ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeaderRow(colors, history),
                _buildDateNavigator(context, colors, history),
                if (history.sales.isNotEmpty)
                  _buildBlueOmzetCard(colors, history),
                Expanded(
                  child: _buildSalesList(
                    context,
                    colors,
                    history,
                    onSelect: (sale) => _openReceipt(context, sale),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeaderRow(
    AppColors colors,
    HistoryProvider history, {
    double horizontalPad = 16,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 10, horizontalPad, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Riwayat Penjualan',
                  style: AppTextStyles.titleScreen(colors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'Catatan transaksi lokal tersimpan di SQLite',
                  style: AppTextStyles.captionMeta(colors.textSecondary),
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
    );
  }

  Widget _buildDateNavigator(
    BuildContext context,
    AppColors colors,
    HistoryProvider history, {
    double horizontalPad = 16,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 12),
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
    );
  }

  Widget _buildBlueOmzetCard(
    AppColors colors,
    HistoryProvider history, {
    double horizontalPad = 16,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.registerBlue,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Omzet Tanggal Dipilih',
              style: AppTextStyles.captionMeta(
                colors.registerSubtext,
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatRupiah(history.dailyRevenue),
                      style: AppTextStyles.displayTotal(Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.registerChip,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${history.sales.length} transaksi selesai',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.captionMeta(
                        Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.registerChip,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total Item Terjual',
                          style: AppTextStyles.captionMeta(
                            colors.registerSubtext,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${history.totalItemsSold} item',
                          style: AppTextStyles.bodyPrice(Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.registerChip,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rata-rata / Struk',
                          style: AppTextStyles.captionMeta(
                            colors.registerSubtext,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(history.averageTransactionAmount),
                          style: AppTextStyles.bodyPrice(Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSalesList(
    BuildContext context,
    AppColors colors,
    HistoryProvider history, {
    int? selectedId,
    required ValueChanged<SaleTransaction> onSelect,
    double horizontalPad = 16,
  }) {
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
      padding: EdgeInsets.fromLTRB(horizontalPad, 0, horizontalPad, 16),
      itemCount: history.sales.length,
      separatorBuilder: (_, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final sale = history.sales[index];
        final isSelected = selectedId != null && sale.id == selectedId;
        final totalItemCount = sale.items.fold<int>(
          0,
          (sum, item) => sum + item.quantity,
        );

        return Material(
          color: isSelected ? colors.accentTint : colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.card),
            side: BorderSide(
              color: isSelected ? colors.accentPrimary : colors.borderDefault,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelect(sale),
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

  Widget _buildTabletDetailPane(
    BuildContext context,
    AppColors colors,
    String storeName,
    SaleTransaction? sale,
  ) {
    if (sale == null) {
      return Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.borderDefault),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(24),
        child: Text(
          'Pilih transaksi di sebelah kiri untuk melihat detail struk.',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMain(colors.textSecondary),
        ),
      );
    }

    return Container(
      key: const ValueKey('history_tablet_detail_pane'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderDefault),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Detail ${sale.receiptNumber}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleCard(colors.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.actionGreenSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Lunas',
                  style: AppTextStyles.captionMeta(
                    colors.actionGreenText,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${IndonesianDateFormatter.formatDateTime(sale.createdAt)} · $storeName',
            style: AppTextStyles.captionMeta(colors.textSecondary),
          ),
          const SizedBox(height: 12),
          const ReceiptDashedDivider(),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: sale.items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = sale.items[index];
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.nameSnapshot,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.captionMeta(
                              colors.textPrimary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${item.quantity} x ${formatRupiah(item.unitPrice)}',
                            style: AppTextStyles.captionMeta(
                              colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(item.subtotal),
                      style: AppTextStyles.bodyPrice(colors.textPrimary),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          const ReceiptDashedDivider(),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Total Belanja',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMain(
                    colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRupiah(sale.total),
                style: AppTextStyles.titleCard(colors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tunai Diterima',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionMeta(colors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRupiah(sale.amountPaid),
                style: AppTextStyles.captionMeta(
                  colors.textPrimary,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Kembalian',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionMeta(colors.textSecondary),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRupiah(sale.changeAmount),
                style: AppTextStyles.bodyPrice(colors.actionGreenText),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => copyReceiptToClipboard(
              context,
              transaction: sale,
              storeName: storeName,
            ),
            icon: const Icon(Icons.content_copy_rounded, size: 16),
            label: const Text('Salin Struk'),
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.accentTint,
              foregroundColor: colors.accentTintText,
              side: BorderSide.none,
            ),
          ),
        ],
      ),
    );
  }
}
