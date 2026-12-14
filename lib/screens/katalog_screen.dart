import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/catalog_product.dart';
import '../providers/catalog_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../widgets/empty_state_view.dart';
import '../widgets/pos_search_field.dart';
import '../widgets/product_thumbnail.dart';
import '../widgets/responsive_center.dart';
import 'barcode_scanner_screen.dart';
import 'product_detail_screen.dart';

/// Online catalog reference tab matching Figma `03 Katalog (API)`, `03b`, `03c`, `03d`.
class KatalogScreen extends StatefulWidget {
  const KatalogScreen({super.key, required this.onOpenKasir});

  final VoidCallback onOpenKasir;

  @override
  State<KatalogScreen> createState() => _KatalogScreenState();
}

class _KatalogScreenState extends State<KatalogScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openDetail(CatalogProduct product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(
          product: product,
          onOpenKasir: widget.onOpenKasir,
        ),
      ),
    );
  }

  void _clearSearchAndFilters(CatalogProvider catalog) {
    _searchController.clear();
    catalog.onSearchChanged('');
    if (catalog.selectedCategoryKey != null) {
      catalog.selectCategory(null);
    }
  }

  Future<void> _scanBarcodeIntoSearch(CatalogProvider catalog) async {
    final scanned = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const BarcodeScannerScreen(lookupOnly: true),
      ),
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      final code = scanned.trim();
      _searchController.text = code;
      _searchController.selection = TextSelection.collapsed(
        offset: code.length,
      );
      catalog.onSearchChanged(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final catalog = context.watch<CatalogProvider>();
    final store = context.watch<StoreProvider>();
    final storeIds = store.items.map((p) => p.catalogProductId).toSet();

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Katalog Produk',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleScreen(colors.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '27.108 produk ritel · barcode asli',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.captionMeta(colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (!catalog.isOfflineCache &&
                      catalog.status == CatalogStatus.data) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.actionGreenSoft,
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
                            'API Aktif',
                            style: AppTextStyles.captionMeta(
                              colors.actionGreenText,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: PosSearchField(
                controller: _searchController,
                hintText: 'Cari nama produk atau SKU...',
                onChanged: catalog.onSearchChanged,
                onClear: () {
                  _searchController.clear();
                  catalog.onSearchChanged('');
                },
                scanButtonKey: const ValueKey('katalog_scan_button'),
                onScanPressed: () => _scanBarcodeIntoSearch(catalog),
              ),
            ),
            if (catalog.categories.isNotEmpty) ...[
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: catalog.categories.length + 1,
                  separatorBuilder: (_, index) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return _CategoryChip(
                        label: 'Semua',
                        selected: catalog.selectedCategoryKey == null,
                        onTap: () => catalog.selectCategory(null),
                      );
                    }
                    final category = catalog.categories[index - 1];
                    return _CategoryChip(
                      label: category.name,
                      selected: catalog.selectedCategoryKey == category.key,
                      onTap: () => catalog.selectCategory(category.key),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (catalog.isOfflineCache &&
                catalog.status == CatalogStatus.data) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Container(
                  key: const ValueKey('catalog_offline_banner'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.warningTint,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: colors.borderDefault),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 18,
                        color: colors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Mode offline (data SQLite terakhir)',
                              style: AppTextStyles.captionMeta(
                                colors.warning,
                                weight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              catalog.offlineNotice ??
                                  'Periksa internet Anda lalu coba lagi.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.captionMeta(
                                colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        key: const ValueKey('catalog_offline_retry_button'),
                        onPressed: catalog.refresh,
                        child: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Expanded(
              child: RefreshIndicator(
                color: colors.accentPrimary,
                onRefresh: catalog.refresh,
                child: _buildStateBody(colors, catalog, storeIds),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStateBody(
    AppColors colors,
    CatalogProvider catalog,
    Set<String> storeIds,
  ) {
    switch (catalog.status) {
      case CatalogStatus.loading:
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: const EmptyStateView(
                icon: Icons.inventory_2_rounded,
                title: 'Memuat katalog produk...',
                description: 'Mengambil 20 produk halaman pertama dari server.',
                isLoading: true,
              ),
            ),
          ),
        );
      case CatalogStatus.error:
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: EmptyStateView(
                icon: Icons.wifi_off_rounded,
                title: 'Gagal memuat katalog',
                description:
                    catalog.errorMessage ??
                    'Periksa sambungan internet Anda lalu coba lagi.',
                isError: true,
                actionLabel: catalog.canRetry ? 'Coba Lagi' : null,
                onAction: catalog.canRetry ? catalog.loadInitial : null,
              ),
            ),
          ),
        );
      case CatalogStatus.empty:
        return LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: SizedBox(
              height: constraints.maxHeight,
              child: EmptyStateView(
                icon: Icons.search_rounded,
                title: 'Produk tidak ditemukan',
                description: catalog.searchQuery.isNotEmpty
                    ? 'Tidak ada produk yang cocok dengan "${catalog.searchQuery}".'
                    : 'Tidak ada produk pada kategori ini.',
                actionLabel: 'Hapus Pencarian',
                usePrimaryAction: false,
                onAction: () => _clearSearchAndFilters(catalog),
              ),
            ),
          ),
        );
      case CatalogStatus.data:
        return LayoutBuilder(
          builder: (context, constraints) {
            final columns = ResponsiveBreakpoints.catalogGridColumns(
              constraints.maxWidth,
            );
            return NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (catalog.hasMore &&
                    !catalog.isLoadingMore &&
                    notification.metrics.pixels >=
                        notification.metrics.maxScrollExtent - 240) {
                  catalog.loadMore();
                }
                return false;
              },
              child: Column(
                children: [
                  Expanded(
                    child: GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        mainAxisExtent: 238,
                      ),
                      itemCount: catalog.items.length,
                      itemBuilder: (context, index) {
                        final product = catalog.items[index];
                        final inStore = storeIds.contains(product.id);
                        return _CatalogProductCard(
                          product: product,
                          inStore: inStore,
                          onTap: () => _openDetail(product),
                        );
                      },
                    ),
                  ),
                  if (catalog.isLoadingMore || catalog.loadMoreError != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                      child: _buildPaginationFooter(colors, catalog),
                    ),
                ],
              ),
            );
          },
        );
    }
  }

  Widget _buildPaginationFooter(AppColors colors, CatalogProvider catalog) {
    if (catalog.isLoadingMore) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: colors.accentPrimary,
            ),
          ),
        ),
      );
    }

    if (catalog.loadMoreError != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: colors.danger),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                catalog.loadMoreError!,
                style: AppTextStyles.captionMeta(colors.danger),
              ),
            ),
            TextButton(
              onPressed: catalog.loadMore,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    if (catalog.hasMore) {
      return OutlinedButton(
        onPressed: catalog.loadMore,
        child: const Text('Muat Halaman Berikutnya'),
      );
    }

    return const SizedBox.shrink();
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: selected ? colors.accentPrimary : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        side: BorderSide(
          color: selected ? colors.accentPrimary : colors.borderDefault,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            child: Text(
              label,
              style: AppTextStyles.captionMeta(
                selected ? colors.onAccent : colors.textPrimary,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CatalogProductCard extends StatelessWidget {
  const _CatalogProductCard({
    required this.product,
    required this.inStore,
    required this.onTap,
  });

  final CatalogProduct product;
  final bool inStore;
  final VoidCallback onTap;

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
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: ProductThumbnail(
                  imageUrl: product.imageUrl,
                  width: double.infinity,
                  height: 104,
                  borderRadius: 10,
                  iconSize: 28,
                  heroTag: 'catalog-product-${product.id}',
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMain(
                    colors.textPrimary,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              if (inStore)
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: colors.actionGreenSoft,
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: colors.actionGreenText,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Di Toko',
                        style: AppTextStyles.captionMeta(
                          colors.actionGreenText,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: colors.subtle,
                    borderRadius: BorderRadius.circular(AppRadii.chip),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    product.sku.isEmpty ? 'Referensi' : 'SKU ${product.sku}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionMeta(colors.textSecondary),
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                product.price > 0 ? formatRupiah(product.price) : 'Atur Harga',
                style: AppTextStyles.bodyPrice(colors.accentPrimary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
