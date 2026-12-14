import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../models/catalog_product.dart';
import '../models/store_product.dart';
import '../providers/cart_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/store_provider.dart';
import '../services/catalog_api_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_formatter.dart';
import '../widgets/circular_icon_button.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/floating_cart_dock.dart';
import '../widgets/manual_product_dialog.dart';
import '../widgets/pos_search_field.dart';
import '../widgets/product_thumbnail.dart';
import '../widgets/receipt_dashed_divider.dart';
import '../widgets/responsive_center.dart';
import 'barcode_scanner_screen.dart';
import 'checkout_screen.dart';
import 'product_detail_screen.dart';

/// Primary minimarket POS register matching POS v4 mobile (`02a`/`02b`) & tablet (`T1`/`T6`).
class KasirScreen extends StatefulWidget {
  const KasirScreen({super.key, required this.onOpenCatalog});

  final VoidCallback onOpenCatalog;

  @override
  State<KasirScreen> createState() => _KasirScreenState();
}

class _KasirScreenState extends State<KasirScreen> {
  final _searchController = TextEditingController();
  Timer? _catalogSearchDebounce;
  int _catalogSearchGeneration = 0;
  bool _isSearchingCatalog = false;
  List<CatalogProduct> _catalogResults = const [];
  final Set<String> _importingCatalogIds = <String>{};

  @override
  void dispose() {
    _catalogSearchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String raw) {
    context.read<StoreProvider>().setSearchQuery(raw);
    _catalogSearchDebounce?.cancel();
    final trimmed = raw.trim();
    final gen = ++_catalogSearchGeneration;

    if (trimmed.length < 2) {
      setState(() {
        _isSearchingCatalog = false;
        _catalogResults = const [];
      });
      return;
    }

    setState(() {
      _isSearchingCatalog = true;
    });

    _catalogSearchDebounce = Timer(const Duration(milliseconds: 280), () async {
      CatalogApi? api;
      try {
        api = context.read<CatalogApi>();
      } catch (_) {
        api = null;
      }
      if (api == null) {
        if (!mounted || gen != _catalogSearchGeneration) return;
        setState(() {
          _isSearchingCatalog = false;
          _catalogResults = const [];
        });
        return;
      }

      try {
        final results = await api.searchProducts(trimmed);
        if (!mounted || gen != _catalogSearchGeneration) return;
        setState(() {
          _isSearchingCatalog = false;
          _catalogResults = results;
        });
      } catch (_) {
        if (!mounted || gen != _catalogSearchGeneration) return;
        setState(() {
          _isSearchingCatalog = false;
          _catalogResults = const [];
        });
      }
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _onSearchChanged('');
  }

  String _normalizeBarcodeKey(String raw) {
    final trimmed = raw.trim().toLowerCase();
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isNotEmpty) {
      return digits.replaceFirst(RegExp(r'^0+'), '');
    }
    return trimmed;
  }

  Future<void> _quickAddCatalogProduct(CatalogProduct product) async {
    if (_importingCatalogIds.contains(product.id)) return;
    final storeProvider = context.read<StoreProvider>();
    final cartProvider = context.read<CartProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final existing =
        storeProvider.findByCatalogId(product.id) ??
        storeProvider.findBySku(product.sku);
    if (existing != null) {
      cartProvider.addProduct(existing);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('${existing.name} masuk ke keranjang.')),
        );
      return;
    }

    if (product.price <= 0) {
      final created = await showAddManualProductDialog(
        context,
        initialName: product.name,
        initialSku: product.sku,
        catalogProduct: product,
      );
      if (created != null && mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('${created.name} masuk barang toko & keranjang.'),
            ),
          );
      }
      return;
    }

    setState(() => _importingCatalogIds.add(product.id));
    try {
      final saved = await storeProvider.importOrUpdateProduct(
        catalogProduct: product,
        salePrice: product.price,
        unitLabel: 'pcs',
      );
      cartProvider.addProduct(saved);
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${saved.name} masuk barang toko & keranjang.'),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _importingCatalogIds.remove(product.id));
      }
    }
  }

  void _openCatalogDetail(CatalogProduct product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(product: product),
      ),
    );
  }

  void _openCheckout() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const CheckoutScreen()));
  }

  void _openScanner() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BarcodeScannerScreen()),
    );
  }

  Future<void> _openManualProduct() async {
    final created = await showAddManualProductDialog(context);
    if (created != null && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${created.name} ditambahkan ke toko dan keranjang.'),
          ),
        );
    }
  }

  void _handleHoldAction(CartProvider cart) {
    if (cart.items.isNotEmpty) {
      final held = cart.holdCurrentCart();
      if (held != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '${held.label} (${held.totalItems} item) ditahan sementara.',
              ),
            ),
          );
      }
      return;
    }

    if (cart.heldOrders.isNotEmpty) {
      _showHeldOrdersSheet(cart);
    }
  }

  Future<void> _showHeldOrdersSheet(CartProvider cart) async {
    final colors = context.appColors;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final liveCart = sheetContext.watch<CartProvider>();
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderDashed,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Transaksi Ditahan (${liveCart.heldOrders.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.titleScreen(colors.textPrimary),
                          ),
                          Text(
                            'Lanjutkan antrean pembeli yang tertunda',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.captionMeta(colors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (liveCart.heldOrders.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'Belum ada transaksi yang ditahan.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMain(colors.textSecondary),
                    ),
                  )
                else
                  for (final order in liveCart.heldOrders) ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.canvas,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.borderDefault),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      order.label,
                                      style: AppTextStyles.bodyMain(
                                        colors.textPrimary,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${IndonesianDateFormatter.formatTime(order.createdAt)} · ${order.totalItems} pcs',
                                      style: AppTextStyles.captionMeta(
                                        colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                formatRupiah(order.totalAmount),
                                style: AppTextStyles.bodyPrice(
                                  colors.accentPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: () {
                                    liveCart.resumeHeldOrder(order.id);
                                    Navigator.of(sheetContext).pop();
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor: colors.registerBlue,
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size(0, 42),
                                  ),
                                  child: const Text('Lanjutkan'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () =>
                                    liveCart.deleteHeldOrder(order.id),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.danger,
                                  side: BorderSide(color: colors.danger),
                                  minimumSize: const Size(0, 42),
                                ),
                                child: const Text('Hapus'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        );
      },
    );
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
    final storeProvider = context.read<StoreProvider>();
    final cartProvider = context.read<CartProvider>();
    final messenger = ScaffoldMessenger.of(context);

    final updated = await showDialog<bool>(
      context: context,
      builder: (_) => _EditStoreProductDialog(
        product: product,
        storeProvider: storeProvider,
        cartProvider: cartProvider,
      ),
    );
    if (updated == true && mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            margin: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              cartProvider.totalItems > 0 ? 100 : 16,
            ),
            content: const Text('Harga barang diperbarui.'),
          ),
        );
    }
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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isTablet = constraints.maxWidth >= 840;
          if (isTablet) {
            return _buildTabletSplitWorkspace(
              colors: colors,
              outerWidth: constraints.maxWidth,
              store: store,
              filtered: filtered,
              cart: cart,
              cartQuantities: cartQuantities,
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildMobileRegisterHeader(
                colors: colors,
                storeName: storeName,
                storeCount: store.items.length,
                cart: cart,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: PosSearchField(
                  controller: _searchController,
                  hintText: 'Scan barcode atau cari barang...',
                  onChanged: _onSearchChanged,
                  onClear: _clearSearch,
                  scanButtonKey: const ValueKey('kasir_scan_button'),
                  onScanPressed: _openScanner,
                ),
              ),
              _buildQuickActionStrip(colors, cart),
              Expanded(
                child: _buildStoreCatalogBody(
                  colors: colors,
                  outerWidth: constraints.maxWidth,
                  store: store,
                  filtered: filtered,
                  cart: cart,
                  cartQuantities: cartQuantities,
                  showCartControlsInCard: true,
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: cart.totalItems > 0
                    ? FloatingCartDock(
                        key: const ValueKey('floating_cart_dock'),
                        totalItems: cart.totalItems,
                        totalAmount: cart.totalAmount,
                        showAmount: false,
                        onCheckout: _openCheckout,
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMobileRegisterHeader({
    required AppColors colors,
    required String storeName,
    required int storeCount,
    required CartProvider cart,
  }) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, topPad + 10, 16, 14),
      decoration: BoxDecoration(
        color: colors.registerBlue,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: colors.registerChip,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.point_of_sale_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            storeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMain(
                              Colors.white,
                              weight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '$storeCount barang toko aktif',
                            style: AppTextStyles.captionMeta(
                              colors.registerSubtext,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: colors.registerChip,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: colors.actionGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Online',
                      style: AppTextStyles.captionMeta(
                        Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL BELANJA',
                      style: AppTextStyles.captionMeta(
                        colors.registerSubtext,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cart.totalItems > 0
                          ? '${cart.totalItems} item terpilih'
                          : 'Siap scan atau pilih barang',
                      style: AppTextStyles.captionMeta(Colors.white),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatRupiah(cart.totalAmount),
                style: AppTextStyles.displayTotal(Colors.white),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionStrip(AppColors colors, CartProvider cart) {
    final hasActiveCart = cart.items.isNotEmpty;
    final heldCount = cart.heldOrders.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Row(
        children: [
          _StripChip(
            key: const ValueKey('kasir_manual_button'),
            icon: Icons.add_rounded,
            label: 'Manual',
            backgroundColor: colors.accentTint,
            foregroundColor: colors.accentTintText,
            onTap: _openManualProduct,
          ),
          const SizedBox(width: 8),
          _StripChip(
            key: const ValueKey('kasir_hold_button'),
            icon: hasActiveCart
                ? Icons.pause_circle_outline_rounded
                : Icons.receipt_long_rounded,
            label: hasActiveCart
                ? 'Tahan'
                : (heldCount > 0 ? 'Antrean ($heldCount)' : 'Tahan'),
            backgroundColor: hasActiveCart || heldCount > 0
                ? colors.warningTint
                : colors.surface,
            foregroundColor: hasActiveCart || heldCount > 0
                ? colors.warning
                : colors.textSecondary,
            borderColor: hasActiveCart || heldCount > 0
                ? null
                : colors.borderDefault,
            onTap: hasActiveCart || heldCount > 0
                ? () => _handleHoldAction(cart)
                : null,
          ),
          if (hasActiveCart && heldCount > 0) ...[
            const SizedBox(width: 8),
            _StripChip(
              key: const ValueKey('kasir_held_list_button'),
              icon: Icons.queue_rounded,
              label: 'Antrean ($heldCount)',
              backgroundColor: colors.surface,
              foregroundColor: colors.accentPrimary,
              borderColor: colors.borderDefault,
              onTap: () => _showHeldOrdersSheet(cart),
            ),
          ],
          const Spacer(),
          if (hasActiveCart)
            _StripChip(
              key: const ValueKey('kasir_clear_button'),
              icon: Icons.refresh_rounded,
              label: 'Batal',
              backgroundColor: colors.surface,
              foregroundColor: colors.danger,
              borderColor: colors.borderDefault,
              onTap: cart.clear,
            ),
        ],
      ),
    );
  }

  Widget _buildTabletSplitWorkspace({
    required AppColors colors,
    required double outerWidth,
    required StoreProvider store,
    required List<StoreProduct> filtered,
    required CartProvider cart,
    required Map<int, int> cartQuantities,
  }) {
    return Padding(
      key: const ValueKey('kasir_tablet_split_layout'),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: PosSearchField(
                          controller: _searchController,
                          hintText: 'Scan barcode atau cari nama barang / SKU...',
                          onChanged: _onSearchChanged,
                          onClear: _clearSearch,
                          scanButtonKey: const ValueKey('kasir_scan_button'),
                          onScanPressed: _openScanner,
                        ),
                      ),
                      const SizedBox(width: 10),
                      _StripChip(
                        key: const ValueKey('kasir_manual_button'),
                        icon: Icons.add_rounded,
                        label: 'Produk Manual',
                        height: 46,
                        backgroundColor: colors.accentTint,
                        foregroundColor: colors.accentTintText,
                        onTap: _openManualProduct,
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${store.items.length} barang toko aktif',
                        style: AppTextStyles.captionMeta(colors.textSecondary),
                      ),
                      if (cart.heldOrders.isNotEmpty)
                        _StripChip(
                          key: const ValueKey('kasir_held_list_button'),
                          icon: Icons.queue_rounded,
                          label: 'Antrean (${cart.heldOrders.length})',
                          height: 30,
                          backgroundColor: colors.warningTint,
                          foregroundColor: colors.warning,
                          onTap: () => _showHeldOrdersSheet(cart),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: _buildStoreCatalogBody(
                    colors: colors,
                    outerWidth: outerWidth,
                    store: store,
                    filtered: filtered,
                    cart: cart,
                    cartQuantities: cartQuantities,
                    showCartControlsInCard: false,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          SizedBox(
            width: 356,
            child: _buildTabletTicketPane(colors, cart),
          ),
        ],
      ),
    );
  }

  Widget _buildTabletTicketPane(AppColors colors, CartProvider cart) {
    final hasItems = cart.items.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.borderDefault),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            color: colors.subtle,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Struk Berjalan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleCard(colors.textPrimary),
                      ),
                      Text(
                        '${cart.totalItems} item terpilih',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.captionMeta(colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StripChip(
                      key: const ValueKey('kasir_hold_button'),
                      icon: Icons.pause_rounded,
                      label: 'Tahan',
                      height: 30,
                      backgroundColor: hasItems
                          ? colors.warningTint
                          : colors.surface,
                      foregroundColor: hasItems
                          ? colors.warning
                          : colors.textSecondary,
                      onTap: hasItems ? () => _handleHoldAction(cart) : null,
                    ),
                    if (hasItems) ...[
                      const SizedBox(width: 6),
                      _StripChip(
                        key: const ValueKey('kasir_clear_button'),
                        icon: Icons.close_rounded,
                        label: 'Batal',
                        height: 30,
                        backgroundColor: colors.surface,
                        foregroundColor: colors.danger,
                        borderColor: colors.borderDefault,
                        onTap: cart.clear,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: !hasItems
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.point_of_sale_rounded,
                            size: 38,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Siap melayani transaksi baru',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMain(
                              colors.textPrimary,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Scan barcode atau ketuk produk di sebelah kiri.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.captionMeta(
                              colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: colors.borderDefault),
                    itemBuilder: (context, index) =>
                        _buildTicketLineItem(colors, cart, cart.items[index]),
                  ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            color: colors.subtle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ReceiptDashedDivider(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Total Belanja',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMain(colors.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(cart.totalAmount),
                      style: AppTextStyles.titleScreen(colors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: hasItems ? _openCheckout : null,
                  icon: const Icon(Icons.payments_rounded, size: 18),
                  label: const Text('Bayar'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.actionGreen,
                    foregroundColor: colors.onActionGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTicketLineItem(
    AppColors colors,
    CartProvider cart,
    CartItem item,
  ) {
    final id = item.storeProduct.id;
    final isNewest = id != null && id == cart.lastAddedProductId;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: isNewest ? colors.actionGreenFlash : colors.surface,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.storeProduct.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionMeta(
                    colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: [
                    if (isNewest)
                      Flexible(
                        child: Text(
                          'Baru masuk · ',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.captionMeta(
                            colors.actionGreenText,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Flexible(
                      child: Text(
                        formatRupiah(item.storeProduct.salePrice),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.captionMeta(colors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: colors.subtle,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MiniCircleButton(
                  icon: Icons.remove_rounded,
                  bg: colors.surface,
                  fg: colors.textPrimary,
                  onTap: id == null ? null : () => cart.decrement(id),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Text(
                    '${item.quantity}',
                    style: AppTextStyles.captionMeta(
                      colors.textPrimary,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                _MiniCircleButton(
                  icon: Icons.add_rounded,
                  bg: isNewest ? colors.actionGreen : colors.registerBlue,
                  fg: isNewest ? colors.onActionGreen : Colors.white,
                  onTap: id == null ? null : () => cart.increment(id),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 66,
            child: Text(
              formatRupiah(item.subtotal),
              textAlign: TextAlign.right,
              style: AppTextStyles.captionMeta(
                colors.textPrimary,
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoreCatalogBody({
    required AppColors colors,
    required double outerWidth,
    required StoreProvider store,
    required List<StoreProduct> filtered,
    required CartProvider cart,
    required Map<int, int> cartQuantities,
    required bool showCartControlsInCard,
  }) {
    final trimmedQuery = store.searchQuery.trim();
    final existingCatalogIds = store.items
        .map((p) => p.catalogProductId)
        .toSet();
    final existingNormalizedSkus = store.items
        .map((p) => _normalizeBarcodeKey(p.sku))
        .where((s) => s.isNotEmpty)
        .toSet();
    final onlineMatches = trimmedQuery.length >= 2
        ? _catalogResults
              .where(
                (p) =>
                    !existingCatalogIds.contains(p.id) &&
                    !existingNormalizedSkus.contains(_normalizeBarcodeKey(p.sku)),
              )
              .take(20)
              .toList(growable: false)
        : const <CatalogProduct>[];

    if (store.isLoading && store.items.isEmpty && trimmedQuery.isEmpty) {
      return const EmptyStateView(
        icon: Icons.storefront_rounded,
        title: 'Memuat barang toko...',
        description: 'Mengambil daftar barang lokal dari perangkat.',
        isLoading: true,
      );
    }

    if (store.errorMessage != null &&
        store.items.isEmpty &&
        trimmedQuery.isEmpty) {
      return EmptyStateView(
        icon: Icons.error_outline_rounded,
        title: 'Gagal memuat barang toko',
        description: store.errorMessage!,
        isError: true,
        actionLabel: 'Coba Lagi',
        onAction: store.load,
      );
    }

    if (store.items.isEmpty && trimmedQuery.isEmpty) {
      return EmptyStateView(
        icon: Icons.storefront_rounded,
        title: 'Belum ada barang di toko Anda',
        description:
            'Pilih produk dari katalog online lalu tentukan harga jual Anda, atau cari produk langsung di kotak pencarian.',
        actionLabel: 'Buka Katalog Produk',
        onAction: widget.onOpenCatalog,
      );
    }

    if (filtered.isEmpty && onlineMatches.isEmpty && !_isSearchingCatalog) {
      return EmptyStateView(
        icon: Icons.search_rounded,
        title: 'Barang tidak ditemukan',
        description: 'Tidak ada barang toko atau katalog yang cocok dengan pencarian Anda.',
        actionLabel: 'Hapus Pencarian',
        usePrimaryAction: false,
        onAction: _clearSearch,
      );
    }

    final columns = ResponsiveBreakpoints.kasirGridColumns(outerWidth);
    if (columns == 1) {
      final listItems = <Widget>[
        for (final product in filtered)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _StoreProductCard(
              product: product,
              quantityInCart: product.id != null
                  ? (cartQuantities[product.id!] ?? 0)
                  : 0,
              isNewest:
                  product.id != null && product.id == cart.lastAddedProductId,
              showInlineStepper: showCartControlsInCard,
              onShowActions: () => _showProductActionsSheet(product),
              onAddToCart: product.id == null
                  ? null
                  : () => cart.addProduct(product),
              onDecrement: product.id == null
                  ? null
                  : () => cart.decrement(product.id!),
            ),
          ),
        if (_isSearchingCatalog)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accentPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Mencari "$trimmedQuery" di katalog...',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionMeta(colors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        if (onlineMatches.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
            child: Text(
              'Dari Katalog Online (${onlineMatches.length})',
              style: AppTextStyles.captionMeta(
                colors.textSecondary,
                weight: FontWeight.w700,
              ),
            ),
          ),
          for (final product in onlineMatches)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _KasirCatalogMatchCard(
                product: product,
                isImporting: _importingCatalogIds.contains(product.id),
                onOpenDetail: () => _openCatalogDetail(product),
                onQuickAdd: () => _quickAddCatalogProduct(product),
              ),
            ),
        ],
        if (filtered.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Ketuk atau tahan kartu barang untuk ubah harga atau hapus',
              textAlign: TextAlign.center,
              style: AppTextStyles.captionMeta(colors.textSecondary),
            ),
          ),
      ];
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        itemCount: listItems.length,
        itemBuilder: (context, index) => listItems[index],
      );
    }

    final padH = outerWidth >= 840 ? 2.0 : 16.0;
    return CustomScrollView(
      slivers: [
        if (filtered.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(padH, 0, padH, 12),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 142,
              ),
              delegate: SliverChildBuilderDelegate((context, index) {
                final product = filtered[index];
                final qty = product.id != null
                    ? (cartQuantities[product.id!] ?? 0)
                    : 0;
                return _TabletFastTile(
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
        if (onlineMatches.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(padH, 4, padH, 8),
              child: Text(
                'Dari Katalog Online (${onlineMatches.length})',
                style: AppTextStyles.captionMeta(
                  colors.textSecondary,
                  weight: FontWeight.w700,
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(padH, 0, padH, 12),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final product = onlineMatches[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _KasirCatalogMatchCard(
                    product: product,
                    isImporting: _importingCatalogIds.contains(product.id),
                    onOpenDetail: () => _openCatalogDetail(product),
                    onQuickAdd: () => _quickAddCatalogProduct(product),
                  ),
                );
              }, childCount: onlineMatches.length),
            ),
          ),
        ],
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(
              'Ketuk kartu untuk tambah ke struk · tahan untuk ubah harga',
              textAlign: TextAlign.center,
              style: AppTextStyles.captionMeta(colors.textSecondary),
            ),
          ),
        ),
      ],
    );
  }
}

class _StoreProductCard extends StatelessWidget {
  const _StoreProductCard({
    required this.product,
    required this.quantityInCart,
    required this.isNewest,
    required this.showInlineStepper,
    required this.onShowActions,
    required this.onAddToCart,
    required this.onDecrement,
  });

  final StoreProduct product;
  final int quantityInCart;
  final bool isNewest;
  final bool showInlineStepper;
  final VoidCallback onShowActions;
  final VoidCallback? onAddToCart;
  final VoidCallback? onDecrement;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final inCart = quantityInCart > 0;
    final cardColor = isNewest && inCart
        ? colors.actionGreenFlash
        : colors.surface;
    final borderColor = inCart
        ? (isNewest ? colors.actionGreen : colors.accentPrimary)
        : colors.borderDefault;

    return Material(
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: borderColor, width: inCart ? 1.5 : 1),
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
                width: 48,
                height: 48,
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
                        if (isNewest && inCart) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.actionGreenSoft,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'Baru masuk',
                              style: AppTextStyles.captionMeta(
                                colors.actionGreenText,
                                weight: FontWeight.w700,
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
              if (inCart && showInlineStepper)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.subtle,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _MiniCircleButton(
                        icon: Icons.remove_rounded,
                        bg: colors.surface,
                        fg: colors.textPrimary,
                        size: 28,
                        onTap: onDecrement,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '$quantityInCart',
                          style: AppTextStyles.bodyPrice(colors.textPrimary),
                        ),
                      ),
                      _MiniCircleButton(
                        key: ValueKey('add_to_cart_${product.id}'),
                        icon: Icons.add_rounded,
                        bg: isNewest ? colors.actionGreen : colors.accentPrimary,
                        fg: isNewest ? colors.onActionGreen : colors.onAccent,
                        size: 28,
                        onTap: onAddToCart,
                      ),
                    ],
                  ),
                )
              else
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

class _TabletFastTile extends StatelessWidget {
  const _TabletFastTile({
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
    final active = quantityInCart > 0;
    return Material(
      key: ValueKey('add_to_cart_${product.id}'),
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(
          color: active ? colors.accentPrimary : colors.borderDefault,
          width: active ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAddToCart,
        onLongPress: onShowActions,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ProductThumbnail(
                    imageUrl: product.imageUrl,
                    width: 36,
                    height: 36,
                    borderRadius: 10,
                    iconSize: 18,
                  ),
                  if (active)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accentPrimary,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Text(
                        '${quantityInCart}x',
                        style: AppTextStyles.captionMeta(
                          colors.onAccent,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyMain(
                  colors.textPrimary,
                  weight: FontWeight.w700,
                ),
              ),
              Text(
                formatRupiah(product.salePrice),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodyPrice(colors.accentPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StripChip extends StatelessWidget {
  const _StripChip({
    super.key,
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.borderColor,
    this.height = 34,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color? borderColor;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.55 : 1,
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: borderColor != null
              ? BorderSide(color: borderColor!)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: foregroundColor),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    style: AppTextStyles.captionMeta(
                      foregroundColor,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniCircleButton extends StatelessWidget {
  const _MiniCircleButton({
    super.key,
    required this.icon,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.size = 24,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: size * 0.54, color: fg),
        ),
      ),
    );
  }
}

class _EditStoreProductDialog extends StatefulWidget {
  const _EditStoreProductDialog({
    required this.product,
    required this.storeProvider,
    required this.cartProvider,
  });

  final StoreProduct product;
  final StoreProvider storeProvider;
  final CartProvider cartProvider;

  @override
  State<_EditStoreProductDialog> createState() =>
      _EditStoreProductDialogState();
}

class _EditStoreProductDialogState extends State<_EditStoreProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceController;
  late final TextEditingController _unitController;
  late final TextEditingController _skuController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: widget.product.salePrice.toString(),
    );
    _unitController = TextEditingController(text: widget.product.unitLabel);
    _skuController = TextEditingController(text: widget.product.sku);
  }

  @override
  void dispose() {
    _priceController.dispose();
    _unitController.dispose();
    _skuController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final nextPrice = parseRupiah(_priceController.text)!;
    final nextUnit = _unitController.text.trim();
    final nextSku = _skuController.text.trim();

    final saved = await widget.storeProvider.updateProduct(
      widget.product,
      salePrice: nextPrice,
      unitLabel: nextUnit,
      sku: nextSku,
    );
    widget.cartProvider.syncProduct(saved);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AlertDialog(
      backgroundColor: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.borderDefault),
      ),
      title: Text(
        'Ubah Barang Toko',
        style: AppTextStyles.titleCard(colors.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.product.name,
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
                controller: _priceController,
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
                controller: _unitController,
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Satuan wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Text(
                'Barcode / SKU',
                style: AppTextStyles.captionMeta(
                  colors.textPrimary,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              TextFormField(
                key: const ValueKey('edit_sku_field'),
                controller: _skuController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'Contoh: 8992761122334',
                ),
              ),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isSaving
                    ? null
                    : () => Navigator.of(context).pop(false),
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
                onPressed: _isSaving ? null : _submit,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                child: const Text('Simpan'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KasirCatalogMatchCard extends StatelessWidget {
  const _KasirCatalogMatchCard({
    required this.product,
    required this.isImporting,
    required this.onOpenDetail,
    required this.onQuickAdd,
  });

  final CatalogProduct product;
  final bool isImporting;
  final VoidCallback onOpenDetail;
  final VoidCallback onQuickAdd;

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
        onTap: onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ProductThumbnail(
                imageUrl: product.imageUrl,
                width: 46,
                height: 46,
                borderRadius: 10,
                iconSize: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                          ? 'Katalog Online'
                          : 'SKU ${product.sku} · Katalog',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.captionMeta(colors.textSecondary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.price > 0
                          ? formatRupiah(product.price)
                          : 'Atur Harga',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyPrice(colors.accentPrimary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                key: ValueKey('kasir_catalog_quick_add_${product.id}'),
                color: colors.actionGreenSoft,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: isImporting ? null : onQuickAdd,
                  child: SizedBox(
                    height: 36,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Center(
                        child: isImporting
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: colors.actionGreenText,
                                ),
                              )
                            : Text(
                                '+ Jual',
                                style: AppTextStyles.captionMeta(
                                  colors.actionGreenText,
                                  weight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
