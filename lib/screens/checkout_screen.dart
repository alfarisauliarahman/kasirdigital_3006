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

enum _PaymentMethod { cash, qris }

/// POS v4 checkout screen with Tunai/QRIS mode, 4x3 POS numpad & swipe-to-delete.
class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _cashController = TextEditingController();
  _PaymentMethod _method = _PaymentMethod.cash;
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

  void _appendDigits(String digits) {
    final current = _cashController.text;
    if (current.length + digits.length > 9) return;
    final next = (current == '0' && digits != '000')
        ? digits
        : '$current$digits';
    final normalized = next.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    setState(() {
      _submitError = null;
      _cashController.text = normalized;
      _cashController.selection = TextSelection.collapsed(
        offset: normalized.length,
      );
    });
  }

  void _backspaceDigit() {
    final current = _cashController.text;
    if (current.isEmpty) return;
    final next = current.substring(0, current.length - 1);
    setState(() {
      _submitError = null;
      _cashController.text = next;
      _cashController.selection = TextSelection.collapsed(offset: next.length);
    });
  }

  Future<void> _commitSale() async {
    final cart = context.read<CartProvider>();
    final total = cart.totalAmount;
    final amountToPay = _method == _PaymentMethod.qris
        ? total
        : parseRupiah(_cashController.text);

    if (cart.isSaving ||
        cart.items.isEmpty ||
        amountToPay == null ||
        amountToPay < total) {
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _submitError = null);

    final historyProvider = context.read<HistoryProvider>();
    final navigator = Navigator.of(context);

    try {
      final transaction = await cart.checkoutCash(amountToPay);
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
    final canSubmit = _method == _PaymentMethod.qris
        ? (cart.items.isNotEmpty && !cart.isSaving)
        : (cart.items.isNotEmpty &&
            !cart.isSaving &&
            parsedCash != null &&
            parsedCash >= total);

    return Scaffold(
      body: Column(
        children: [
          _buildBlueHeader(colors, cart, total),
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
          else
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 720) {
                    return Row(
                      key: const ValueKey('checkout_wide_layout'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 10, 16),
                            child: _buildCartItemsSection(colors, cart),
                          ),
                        ),
                        Expanded(
                          flex: 5,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(10, 12, 16, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildMethodTabs(colors, cart.isSaving),
                                const SizedBox(height: 12),
                                if (_method == _PaymentMethod.cash) ...[
                                  _buildPaymentSummarySection(
                                    colors: colors,
                                    cart: cart,
                                    parsedCash: parsedCash,
                                    total: total,
                                    isInsufficient: isInsufficient,
                                  ),
                                  const SizedBox(height: 12),
                                  _PosNumpad(
                                    enabled: !cart.isSaving,
                                    onDigit: _appendDigits,
                                    onBackspace: _backspaceDigit,
                                  ),
                                ] else
                                  _buildQrisCard(colors, total),
                                const SizedBox(height: 14),
                                _buildSubmitButton(
                                  colors: colors,
                                  cart: cart,
                                  total: total,
                                  canSubmit: canSubmit,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildCartItemsSection(colors, cart),
                              const SizedBox(height: 12),
                              const ReceiptDashedDivider(),
                              const SizedBox(height: 12),
                              _buildMethodTabs(colors, cart.isSaving),
                              const SizedBox(height: 12),
                              if (_method == _PaymentMethod.cash) ...[
                                _buildPaymentSummarySection(
                                  colors: colors,
                                  cart: cart,
                                  parsedCash: parsedCash,
                                  total: total,
                                  isInsufficient: isInsufficient,
                                ),
                                const SizedBox(height: 12),
                                _PosNumpad(
                                  enabled: !cart.isSaving,
                                  onDigit: _appendDigits,
                                  onBackspace: _backspaceDigit,
                                ),
                              ] else
                                _buildQrisCard(colors, total),
                            ],
                          ),
                        ),
                      ),
                      SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                          child: _buildSubmitButton(
                            colors: colors,
                            cart: cart,
                            total: total,
                            canSubmit: canSubmit,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBlueHeader(AppColors colors, CartProvider cart, int total) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, topPad + 8, 16, 14),
      decoration: BoxDecoration(
        color: colors.registerBlue,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                CircularBackButton(
                  onPressed: cart.isSaving
                      ? null
                      : () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pembayaran',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleScreen(Colors.white),
                      ),
                      Text(
                        '${cart.items.length} produk · ${cart.totalItems} item',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.captionMeta(colors.registerSubtext),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatRupiah(total),
            style: AppTextStyles.titleScreen(Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodTabs(AppColors colors, bool disabled) {
    return Row(
      children: [
        Expanded(
          child: _MethodTabButton(
            key: const ValueKey('checkout_method_cash'),
            icon: Icons.payments_rounded,
            label: 'Tunai',
            selected: _method == _PaymentMethod.cash,
            onTap: disabled
                ? null
                : () => setState(() => _method = _PaymentMethod.cash),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _MethodTabButton(
            key: const ValueKey('checkout_method_qris'),
            icon: Icons.qr_code_2_rounded,
            label: 'QRIS',
            selected: _method == _PaymentMethod.qris,
            onTap: disabled
                ? null
                : () => setState(() => _method = _PaymentMethod.qris),
          ),
        ),
      ],
    );
  }

  Widget _buildQrisCard(AppColors colors, int total) {
    return Container(
      key: const ValueKey('checkout_qris_card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderDefault),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: colors.accentTint,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              'QRIS DINAMIS TOKO',
              style: AppTextStyles.captionMeta(
                colors.accentTintText,
                weight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Tunjukkan kode QR ini ke pembeli',
            style: AppTextStyles.titleCard(colors.textPrimary),
          ),
          const SizedBox(height: 14),
          Container(
            width: 184,
            height: 184,
            decoration: BoxDecoration(
              color: colors.subtle,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.borderDefault),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.qr_code_2_rounded,
              size: 148,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            formatRupiah(total),
            style: AppTextStyles.titleScreen(colors.accentPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            'Kasir Digital 3006 · NMID ID102411533006',
            style: AppTextStyles.captionMeta(colors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItemsSection(AppColors colors, CartProvider cart) {
    return Column(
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
                          margin: const EdgeInsets.fromLTRB(16, 0, 16, 84),
                          content: Text('$removedName dihapus dari keranjang.'),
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
      ],
    );
  }

  Widget _buildPaymentSummarySection({
    required AppColors colors,
    required CartProvider cart,
    required int? parsedCash,
    required int total,
    required bool isInsufficient,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                      style: AppTextStyles.bodyMain(colors.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(total),
                    style: AppTextStyles.titleScreen(colors.textPrimary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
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
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: AppTextStyles.titleScreen(
                  isInsufficient ? colors.danger : colors.textPrimary,
                ),
                onChanged: (_) => setState(() => _submitError = null),
                decoration: InputDecoration(
                  hintText: 'Masukkan uang tunai (contoh: 50000)',
                  suffixText: 'IDR',
                  suffixStyle: AppTextStyles.captionMeta(
                    colors.textSecondary,
                    weight: FontWeight.w600,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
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
              const SizedBox(height: 12),
              if (parsedCash == null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Kembalian',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMain(colors.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Masukkan nominal',
                      style: AppTextStyles.bodyMain(colors.textSecondary),
                    ),
                  ],
                )
              else if (isInsufficient)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.danger.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Uang Kurang',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyMain(
                            colors.danger,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Kurang ${formatRupiah(total - parsedCash)}',
                        style: AppTextStyles.bodyPrice(colors.danger),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.actionGreenSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Kembalian',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyMain(
                            colors.actionGreenText,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatRupiah(parsedCash - total),
                        style: AppTextStyles.titleScreen(
                          colors.actionGreenText,
                        ),
                      ),
                    ],
                  ),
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
              borderRadius: BorderRadius.circular(AppRadii.control),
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
    );
  }

  Widget _buildSubmitButton({
    required AppColors colors,
    required CartProvider cart,
    required int total,
    required bool canSubmit,
  }) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        key: const ValueKey('checkout_submit_button'),
        onPressed: canSubmit ? _commitSale : null,
        style: FilledButton.styleFrom(
          backgroundColor: colors.actionGreen,
          foregroundColor: colors.onActionGreen,
        ),
        child: cart.isSaving
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: colors.onActionGreen,
                ),
              )
            : Text(
                _method == _PaymentMethod.qris
                    ? 'Konfirmasi Pembayaran QRIS'
                    : (canSubmit
                        ? 'Terima & Cetak Struk'
                        : 'Lengkapi Pembayaran Tunai'),
              ),
      ),
    );
  }
}

class _MethodTabButton extends StatelessWidget {
  const _MethodTabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: selected ? colors.registerBlue : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected ? colors.registerBlue : colors.borderDefault,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppTextStyles.bodyMain(
                  selected ? Colors.white : colors.textSecondary,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PosNumpad extends StatelessWidget {
  const _PosNumpad({
    required this.enabled,
    required this.onDigit,
    required this.onBackspace,
  });

  final bool enabled;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    Widget keyBtn({
      required Key key,
      required Widget child,
      Color? bg,
      VoidCallback? onTap,
    }) {
      return Expanded(
        child: Material(
          key: key,
          color: bg ?? colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.borderDefault),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: SizedBox(height: 44, child: Center(child: child)),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final row in rows) ...[
          Row(
            children: [
              for (var i = 0; i < row.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                keyBtn(
                  key: ValueKey('numpad_${row[i]}'),
                  onTap: () => onDigit(row[i]),
                  child: Text(
                    row[i],
                    style: AppTextStyles.titleScreen(colors.textPrimary),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            keyBtn(
              key: const ValueKey('numpad_000'),
              bg: colors.subtle,
              onTap: () => onDigit('000'),
              child: Text(
                '000',
                style: AppTextStyles.bodyPrice(colors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            keyBtn(
              key: const ValueKey('numpad_0'),
              onTap: () => onDigit('0'),
              child: Text(
                '0',
                style: AppTextStyles.titleScreen(colors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            keyBtn(
              key: const ValueKey('numpad_backspace'),
              bg: colors.subtle,
              onTap: onBackspace,
              child: Icon(
                Icons.backspace_rounded,
                size: 20,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ],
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
