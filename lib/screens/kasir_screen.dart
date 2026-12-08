import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/store_product.dart';
import '../providers/cart_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../widgets/circular_icon_button.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/floating_cart_dock.dart';
import '../widgets/pos_search_field.dart';
import '../widgets/product_thumbnail.dart';
import '../widgets/receipt_dashed_divider.dart';
import '../widgets/responsive_center.dart';
import 'checkout_screen.dart';

/// Primary cashier POS tab matching Figma `02 Kasir (POS)`, `02b`, `02c`, and `02d`.
class KasirScreen extends StatefulWidget {
  const KasirScreen({super.key, required this.onOpenCatalog});

  final VoidCallback onOpenCatalog;

  @override
  State<KasirScreen> createState() => _KasirScreenState();
}

class _KasirScreenState extends State<KasirScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openCheckout() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CheckoutScreen()));
  }

  Future<void> _showProductActionsSheet(StoreProduct product) async {
    final colors = context.appColors;
    final storeProvider = context.read<StoreProvider>();
    final cartProvider = context.read<CartProvider>();

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderDefault,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  product.name,
                  style: AppTextStyles.titleCard(colors.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'SKU ${product.sku} | Harga saat ini ${formatRupiah(product.salePrice)} / ${product.unitLabel}',
                  style: AppTextStyles.captionMeta(colors.textSecondary),
                ),
                const SizedBox(height: 12),
                const ReceiptDashedDivider(),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const ValueKey('product_action_edit'),
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    _showEditPriceDialog(product);
                  },
                  icon: Icon(
                    Icons.storefront_rounded,
                    size: 20,
                    color: colors.accentPrimary,
                  ),
                  label: const Text('Ubah Harga Jual dan Satuan'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.canvas,
                    foregroundColor: colors.textPrimary,
                    alignment: Alignment.centerLeft,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    final id = product.id;
                    if (id == null) return;
                    await storeProvider.deleteProduct(id);
                    cartProvider.removeItem(id);
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${product.name} dihapus dari barang toko.',
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: colors.danger,
                  ),
                  label: const Text('Hapus dari Barang Toko'),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                    foregroundColor: colors.danger,
                    side: BorderSide(color: colors.danger),
                    alignment: Alignment.centerLeft,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showEditPriceDialog(StoreProduct product) async {
    final formKey = GlobalKey<FormState>();
    final priceController = TextEditingController(
      text: product.salePrice.toString(),
    );
    final unitController = TextEditingController(text: product.unitLabel);
    final colors = context.appColors;
    final storeProvider = context.read<StoreProvider>();
    final cartProvider = context.read<CartProvider>();
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        var isSaving = false;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colors.borderDefault),
              ),
              title: Text(
                'Ubah Harga Barang Toko',
                style: AppTextStyles.titleCard(colors.textPrimary),
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      product.name,
                      style: AppTextStyles.captionMeta(colors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Harga Jual (Rp)',
                      style: AppTextStyles.captionMeta(
                        colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      key: const ValueKey('edit_price_field'),
                      controller: priceController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: AppTextStyles.bodyPrice(colors.textPrimary),
                      validator: (value) {
                        final parsed = parseRupiah(value ?? '');
                        if (parsed == null || parsed <= 0) {
                          return 'Harga jual harus lebih dari Rp0.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Satuan',
                      style: AppTextStyles.captionMeta(
                        colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextFormField(
                      key: const ValueKey('edit_unit_field'),
                      controller: unitController,
                      textInputAction: TextInputAction.done,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Satuan wajib diisi.';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              actions: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isSaving
                            ? null
                            : () => Navigator.of(dialogContext).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.textPrimary,
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        key: const ValueKey('edit_save_button'),
                        onPressed: isSaving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setDialogState(() => isSaving = true);
                                final nextPrice = parseRupiah(
                                  priceController.text,
                                )!;
                                final nextUnit = unitController.text.trim();
                                final saved = await storeProvider.updateProduct(
                                  product,
                                  salePrice: nextPrice,
                                  unitLabel: nextUnit,
                                );
                                cartProvider.syncProduct(saved);
                                if (!dialogContext.mounted) return;
                                Navigator.of(dialogContext).pop();
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text('Harga barang diperbarui.'),
                                  ),
                                );
                              },
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        child: const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );

    priceController.dispose();
    unitController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final storeName = context.select<SettingsProvider, String>(
      (s) => s.storeName,
    );
    final store = context.watch<StoreProvider>();
    final cart = context.watch<CartProvider>();
    final filtered = store.filteredItems;

    final cartQuantities = <int, int>{
      for (final item in cart.items)
        if (item.storeProduct.id != null) item.storeProduct.id!: item.quantity,
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    storeName,
                    style: AppTextStyles.titleScreen(colors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${store.items.length} barang toko aktif',
                    style: AppTextStyles.captionMeta(colors.textSecondary),
                  ),
                ],
              ),
            ),
            if (store.items.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: PosSearchField(
                  controller: _searchController,
                  hintText: 'Cari barang toko atau SKU...',
                  onChanged: store.setSearchQuery,
                  onClear: () {
                    _searchController.clear();
                    store.setSearchQuery('');
                  },
                ),
              ),
            ],
            Expanded(
              child: _buildBody(
                colors: colors,
                store: store,
                filtered: filtered,
                cart: cart,
                cartQuantities: cartQuantities,
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: cart.totalItems > 0
                  ? FloatingCartDock(
                      key: const ValueKey('floating_cart_dock'),
                      totalItems: cart.totalItems,
                      totalAmount: cart.totalAmount,
                      onCheckout: _openCheckout,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required AppColors colors,
    required StoreProvider store,
    required List<StoreProduct> filtered,
    required CartProvider cart,
    required Map<int, int> cartQuantities,
  }) {
    if (store.isLoading && store.items.isEmpty) {
      return const EmptyStateView(
        icon: Icons.storefront_rounded,
        title: 'Memuat barang toko...',
        description: 'Mengambil daftar barang lokal dari perangkat.',
        isLoading: true,
      );
    }

    if (store.errorMessage != null && store.items.isEmpty) {
      return EmptyStateView(
        icon: Icons.error_outline_rounded,
        title: 'Gagal memuat barang toko',
        description: store.errorMessage!,
        isError: true,
        actionLabel: 'Coba Lagi',
        onAction: store.load,
      );
    }

    if (store.items.isEmpty) {
      return EmptyStateView(
        icon: Icons.storefront_rounded,
        title: 'Belum ada barang di toko Anda',
        description:
            'Pilih produk dari katalog online lalu tentukan harga jual Anda untuk mulai bertransaksi.',
        actionLabel: 'Buka Katalog Produk',
        onAction: widget.onOpenCatalog,
      );
    }

    if (filtered.isEmpty) {
      return EmptyStateView(
        icon: Icons.search_rounded,
        title: 'Barang tidak ditemukan',
        description: 'Tidak ada barang toko yang cocok dengan pencarian Anda.',
        actionLabel: 'Hapus Pencarian',
        usePrimaryAction: false,
        onAction: () {
          _searchController.clear();
          store.setSearchQuery('');
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ResponsiveBreakpoints.kasirGridColumns(
          constraints.maxWidth,
        );
        if (columns == 1) {
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: filtered.length + 1,
            separatorBuilder: (_, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              if (index == filtered.length) {
                return Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Ketuk atau tahan kartu barang untuk ubah harga atau hapus',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.captionMeta(colors.textSecondary),
                  ),
                );
              }

              final product = filtered[index];
              final qty = product.id != null
                  ? (cartQuantities[product.id!] ?? 0)
                  : 0;

              return _StoreProductCard(
                product: product,
                quantityInCart: qty,
                onShowActions: () => _showProductActionsSheet(product),
                onAddToCart: product.id == null
                    ? null
                    : () => cart.addProduct(product),
              );
            },
          );
        }

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 108,
                ),
                delegate: SliverChildBuilderDelegate((context, index) {
                  final product = filtered[index];
                  final qty = product.id != null
                      ? (cartQuantities[product.id!] ?? 0)
                      : 0;
                  return _StoreProductCard(
                    product: product,
                    quantityInCart: qty,
                    onShowActions: () => _showProductActionsSheet(product),
                    onAddToCart: product.id == null
                        ? null
                        : () => cart.addProduct(product),
                  );
                }, childCount: filtered.length),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  'Ketuk atau tahan kartu barang untuk ubah harga atau hapus',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.captionMeta(colors.textSecondary),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StoreProductCard extends StatelessWidget {
  const _StoreProductCard({
    required this.product,
    required this.quantityInCart,
    required this.onShowActions,
    required this.onAddToCart,
  });

  final StoreProduct product;
  final int quantityInCart;
  final VoidCallback onShowActions;
  final VoidCallback? onAddToCart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: colors.borderDefault),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onShowActions,
        onLongPress: onShowActions,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ProductThumbnail(
                imageUrl: product.imageUrl,
                width: 52,
                height: 52,
                borderRadius: 10,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMain(
                        colors.textPrimary,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.sku.isEmpty
                          ? product.unitLabel
                          : 'SKU ${product.sku} | ${product.unitLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.captionMeta(colors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            formatRupiah(product.salePrice),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyPrice(
                              colors.accentPrimary,
                            ),
                          ),
                        ),
                        if (quantityInCart > 0) ...[
                          const SizedBox(width: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 160),
                            child: Container(
                              key: ValueKey('qty-$quantityInCart'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colors.accentPrimary,
                                borderRadius: BorderRadius.circular(
                                  AppRadii.chip,
                                ),
                              ),
                              child: Text(
                                '${quantityInCart}x',
                                style: AppTextStyles.captionMeta(
                                  colors.onAccent,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CircularQuickActionButton(
                key: ValueKey('add_to_cart_${product.id}'),
                icon: Icons.add_rounded,
                backgroundColor: colors.accentTint,
                iconColor: colors.accentPrimary,
                tooltip: 'Tambah ${product.name} ke keranjang',
                onPressed: onAddToCart,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
