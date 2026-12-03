import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/cart_provider.dart';
import '../providers/history_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../widgets/circular_icon_button.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/receipt_dashed_divider.dart';
import 'receipt_screen.dart';

/// Cash checkout & swipe-to-delete screen matching Figma `05`, `05b`, and `05c`.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _cashController = TextEditingController();
  String? _submitError;

  @override
  void dispose() {
    _cashController.dispose();
    super.dispose();
  }

  void _setCashAmount(int amount) {
    setState(() {
      _submitError = null;
      _cashController.text = amount.toString();
      _cashController.selection = TextSelection.collapsed(
        offset: _cashController.text.length,
      );
    });
  }

  Future<void> _commitSale() async {
    final cart = context.read<CartProvider>();
    final parsedCash = parseRupiah(_cashController.text);
    if (cart.isSaving ||
        cart.items.isEmpty ||
        parsedCash == null ||
        parsedCash < cart.totalAmount) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _submitError = null);

    final historyProvider = context.read<HistoryProvider>();
    final navigator = Navigator.of(context);

    try {
      final transaction = await cart.checkoutCash(parsedCash);
      await historyProvider.loadForDate(transaction.createdAt);
      if (!mounted) return;
      navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ReceiptScreen(transaction: transaction),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError =
            cart.errorMessage ?? 'Gagal menyimpan transaksi. Coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cart = context.watch<CartProvider>();
    final parsedCash = parseRupiah(_cashController.text);
    final total = cart.totalAmount;
    final isInsufficient = parsedCash != null && parsedCash < total;
    final canSubmit =
        cart.items.isNotEmpty &&
        !cart.isSaving &&
        parsedCash != null &&
        parsedCash >= total;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  CircularBackButton(
                    onPressed: cart.isSaving
                        ? null
                        : () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Pembayaran',
                      style: AppTextStyles.titleScreen(colors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            if (cart.items.isEmpty)
              Expanded(
                child: EmptyStateView(
                  icon: Icons.shopping_bag_rounded,
                  title: 'Keranjang kosong',
                  description:
                      'Tambahkan barang dari kasir terlebih dahulu sebelum menyelesaikan pembayaran.',
                  actionLabel: 'Kembali ke Kasir',
                  onAction: () => Navigator.of(context).maybePop(),
                ),
              )
            else ...[
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in cart.items) ...[
                        _CheckoutItemTile(
                          itemKey: ValueKey('cart_item_${item.storeProduct.id}'),
                          name: item.storeProduct.name,
                          unitPrice: item.storeProduct.salePrice,
                          subtotal: item.subtotal,
                          quantity: item.quantity,
                          isSaving: cart.isSaving,
                          onIncrement: item.storeProduct.id == null
                              ? null
                              : () => cart.increment(item.storeProduct.id!),
                          onDecrement:
                              item.quantity <= 1 ||
                                  cart.isSaving ||
                                  item.storeProduct.id == null
                              ? null
                              : () => cart.decrement(item.storeProduct.id!),
                          onRemove: item.storeProduct.id == null
                              ? null
                              : () {
                                  final removedName = item.storeProduct.name;
                                  cart.removeItem(item.storeProduct.id!);
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        margin: const EdgeInsets.fromLTRB(
                                          16,
                                          0,
                                          16,
                                          84,
                                        ),
                                        content: Text(
                                          '$removedName dihapus dari keranjang.',
                                        ),
                                      ),
                                    );
                                },
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        'Geser baris ke kiri untuk menghapus barang',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.captionMeta(colors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      const ReceiptDashedDivider(),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(AppRadii.card),
                          border: Border.all(color: colors.borderDefault),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Total Belanja (${cart.totalItems} item)',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodyMain(
                                      colors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 180),
                                  child: Text(
                                    formatRupiah(total),
                                    key: ValueKey('total-$total'),
                                    style: AppTextStyles.displayTotal(
                                      colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Uang Diterima (Rp)',
                              style: AppTextStyles.captionMeta(
                                colors.textPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              key: const ValueKey('checkout_cash_field'),
                              controller: _cashController,
                              enabled: !cart.isSaving,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: AppTextStyles.titleScreen(
                                isInsufficient
                                    ? colors.danger
                                    : colors.textPrimary,
                              ),
                              onChanged: (_) =>
                                  setState(() => _submitError = null),
                              decoration: InputDecoration(
                                hintText: 'Masukkan uang tunai (contoh: 50000)',
                                suffixText: 'IDR',
                                suffixStyle: AppTextStyles.captionMeta(
                                  colors.textSecondary,
                                  weight: FontWeight.w600,
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.control,
                                  ),
                                  borderSide: BorderSide(
                                    color: isInsufficient
                                        ? colors.danger
                                        : colors.borderDefault,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: cart.isSaving
                                        ? null
                                        : () => _setCashAmount(total),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: colors.canvas,
                                      foregroundColor: colors.textPrimary,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text('Uang Pas'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: cart.isSaving
                                        ? null
                                        : () => _setCashAmount(50000),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: colors.canvas,
                                      foregroundColor: colors.textPrimary,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text('Rp50.000'),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: cart.isSaving
                                        ? null
                                        : () => _setCashAmount(100000),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: colors.canvas,
                                      foregroundColor: colors.textPrimary,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 10,
                                      ),
                                    ),
                                    child: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text('Rp100.000'),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const ReceiptDashedDivider(),
                            const SizedBox(height: 12),
                            if (parsedCash == null)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Kembalian',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodyMain(
                                        colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Masukkan nominal',
                                    style: AppTextStyles.bodyMain(
                                      colors.textSecondary,
                                    ),
                                  ),
                                ],
                              )
                            else if (isInsufficient)
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Uang Kurang',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodyMain(
                                        colors.danger,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Kurang ${formatRupiah(total - parsedCash)}',
                                    style: AppTextStyles.bodyPrice(
                                      colors.danger,
                                    ),
                                  ),
                                ],
                              )
                            else
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Kembalian',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodyMain(
                                        colors.accentPrimary,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    formatRupiah(parsedCash - total),
                                    style: AppTextStyles.titleScreen(
                                      colors.accentPrimary,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (_submitError != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: colors.surface,
                            borderRadius: BorderRadius.circular(
                              AppRadii.control,
                            ),
                            border: Border.all(color: colors.danger),
                          ),
                          child: Text(
                            _submitError!,
                            style: AppTextStyles.captionMeta(
                              colors.danger,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const ValueKey('checkout_submit_button'),
                    onPressed: canSubmit ? _commitSale : null,
                    child: cart.isSaving
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: colors.onAccent,
                            ),
                          )
                        : Text(
                            canSubmit
                                ? 'Bayar Tunai ${formatRupiah(total)}'
                                : 'Lengkapi Pembayaran Tunai',
                          ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CheckoutItemTile extends StatelessWidget {
  const _CheckoutItemTile({
    required this.itemKey,
    required this.name,
    required this.unitPrice,
    required this.subtotal,
    required this.quantity,
    required this.isSaving,
    required this.onIncrement,
    required this.onDecrement,
    required this.onRemove,
  });

  final Key itemKey;
  final String name;
  final int unitPrice;
  final int subtotal;
  final int quantity;
  final bool isSaving;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Semantics(
      customSemanticsActions: onRemove == null
          ? null
          : {const CustomSemanticsAction(label: 'Hapus barang'): onRemove!},
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Dismissible(
          key: itemKey,
          direction: isSaving || onRemove == null
              ? DismissDirection.none
              : DismissDirection.endToStart,
          onDismissed: (_) => onRemove?.call(),
          background: Container(
            color: colors.danger,
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                  color: colors.onDanger,
                ),
                const SizedBox(width: 6),
                Text(
                  'Hapus',
                  style: AppTextStyles.bodyMain(
                    colors.onDanger,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(AppRadii.card),
              border: Border.all(color: colors.borderDefault),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMain(
                          colors.textPrimary,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatRupiah(unitPrice)} | Subtotal ${formatRupiah(subtotal)}',
                        style: AppTextStyles.captionMeta(colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularQuickActionButton(
                      icon: Icons.remove_rounded,
                      iconSize: 18,
                      backgroundColor: colors.subtle,
                      iconColor: colors.textPrimary,
                      tooltip: 'Kurangi jumlah $name',
                      onPressed: onDecrement,
                    ),
                    SizedBox(
                      width: 24,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 150),
                        child: Text(
                          '$quantity',
                          key: ValueKey('qty-$quantity'),
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyPrice(colors.textPrimary),
                        ),
                      ),
                    ),
                    CircularQuickActionButton(
                      icon: Icons.add_rounded,
                      iconSize: 18,
                      backgroundColor: colors.accentTint,
                      iconColor: colors.accentPrimary,
                      tooltip: 'Tambah jumlah $name',
                      onPressed: onIncrement,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
