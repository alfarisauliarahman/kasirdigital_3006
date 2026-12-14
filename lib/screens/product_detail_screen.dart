import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/catalog_product.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../widgets/circular_icon_button.dart';
import '../widgets/product_thumbnail.dart';

/// Product detail & store price setup screen matching Figma `04` and `04b`.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    this.onOpenKasir,
  });

  final CatalogProduct product;
  final VoidCallback? onOpenKasir;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceController;
  late final TextEditingController _unitController;
  late final TextEditingController _skuController;
  late final bool _alreadyInStore;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = context.read<StoreProvider>().findByCatalogId(
      widget.product.id,
    );
    _alreadyInStore = existing != null;

    final initialPrice = existing != null
        ? existing.salePrice
        : (widget.product.price > 0 ? widget.product.price : null);
    _priceController = TextEditingController(
      text: initialPrice != null ? initialPrice.toString() : '',
    );
    _unitController = TextEditingController(
      text: existing != null ? existing.unitLabel : 'pcs',
    );
    _skuController = TextEditingController(
      text: existing?.sku ?? widget.product.sku,
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    _unitController.dispose();
    _skuController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    final storeProvider = context.read<StoreProvider>();
    final cartProvider = context.read<CartProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final parsedPrice = parseRupiah(_priceController.text)!;
    final unit = _unitController.text.trim();
    final sku = _skuController.text.trim();

    try {
      final saved = await storeProvider.importOrUpdateProduct(
        catalogProduct: widget.product,
        salePrice: parsedPrice,
        unitLabel: unit,
        sku: sku,
      );
      cartProvider.syncProduct(saved);
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _alreadyInStore
                ? 'Harga barang toko diperbarui.'
                : 'Produk tersimpan ke barang toko.',
          ),
          action: widget.onOpenKasir == null
              ? null
              : SnackBarAction(
                  label: 'Lihat Kasir',
                  onPressed: widget.onOpenKasir!,
                ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      messenger.showSnackBar(
        const SnackBar(content: Text('Gagal menyimpan produk ke barang toko.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final product = widget.product;
    final categoryLabel =
        product.category ?? product.categoryKey ?? 'Referensi';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  CircularBackButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Detail Produk',
                      style: AppTextStyles.titleScreen(colors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: colors.borderDefault),
                      ),
                      child: ProductThumbnail(
                        imageUrl: product.imageUrl,
                        width: double.infinity,
                        height: 180,
                        borderRadius: 12,
                        iconSize: 36,
                        heroTag: 'catalog-product-${product.id}',
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_alreadyInStore) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colors.accentTint,
                          borderRadius: BorderRadius.circular(AppRadii.control),
                          border: Border.all(color: colors.accentPrimary),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: colors.accentTintText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Sudah ada di toko Anda. Simpan untuk memperbarui harga jual.',
                                style: AppTextStyles.captionMeta(
                                  colors.accentTintText,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Text(
                      product.name,
                      style: AppTextStyles.titleScreen(colors.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (product.sku.isNotEmpty)
                          _MetaChip(label: 'SKU ${product.sku}'),
                        _MetaChip(label: categoryLabel),
                        if (product.primaryQuantityText != null)
                          _MetaChip(label: product.primaryQuantityText!),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: colors.borderDefault),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Atur Harga Jual Toko Anda',
                              style: AppTextStyles.titleCard(
                                colors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Harga Jual Toko (Rp)',
                                        style: AppTextStyles.captionMeta(
                                          colors.textPrimary,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextFormField(
                                        key: const ValueKey(
                                          'detail_sale_price_field',
                                        ),
                                        controller: _priceController,
                                        keyboardType: TextInputType.number,
                                        inputFormatters: [
                                          FilteringTextInputFormatter
                                              .digitsOnly,
                                        ],
                                        style: AppTextStyles.bodyPrice(
                                          colors.textPrimary,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: 'Contoh: 11000',
                                        ),
                                        validator: (value) {
                                          final parsed = parseRupiah(
                                            value ?? '',
                                          );
                                          if (parsed == null || parsed <= 0) {
                                            return 'Masukkan harga > Rp0.';
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Satuan',
                                        style: AppTextStyles.captionMeta(
                                          colors.textPrimary,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextFormField(
                                        key: const ValueKey(
                                          'detail_unit_field',
                                        ),
                                        controller: _unitController,
                                        textInputAction: TextInputAction.done,
                                        style: AppTextStyles.bodyMain(
                                          colors.textPrimary,
                                          weight: FontWeight.w600,
                                        ),
                                        decoration: const InputDecoration(
                                          hintText: 'pcs / kotak',
                                        ),
                                        validator: (value) {
                                          if (value == null ||
                                              value.trim().isEmpty) {
                                            return 'Wajib diisi.';
                                          }
                                          return null;
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Saran Harga Cepat',
                              style: AppTextStyles.captionMeta(
                                colors.textSecondary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final suggestion
                                    in (product.price > 0
                                        ? <int>{
                                            product.price,
                                            product.price + 500,
                                            product.price + 1000,
                                            product.price + 2000,
                                          }
                                        : const <int>{
                                            3000,
                                            5000,
                                            10000,
                                            15000,
                                          }))
                                  ActionChip(
                                    label: Text(formatRupiah(suggestion)),
                                    backgroundColor: colors.subtle,
                                    side: BorderSide(
                                      color: colors.borderDefault,
                                    ),
                                    labelStyle: AppTextStyles.captionMeta(
                                      colors.textPrimary,
                                      weight: FontWeight.w700,
                                    ),
                                    onPressed: () {
                                      _priceController.text = suggestion
                                          .toString();
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Barcode / SKU (Opsional)',
                              style: AppTextStyles.captionMeta(
                                colors.textPrimary,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              key: const ValueKey('detail_sku_field'),
                              controller: _skuController,
                              textInputAction: TextInputAction.done,
                              style: AppTextStyles.bodyMain(
                                colors.textPrimary,
                                weight: FontWeight.w600,
                              ),
                              decoration: const InputDecoration(
                                hintText: 'Scan atau ketik kode barcode produk',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const ValueKey('detail_save_button'),
                  onPressed: _isSaving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.registerBlue,
                    foregroundColor: Colors.white,
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _alreadyInStore
                              ? 'Perbarui Barang Toko'
                              : 'Simpan ke Barang Toko',
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: colors.subtle,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: AppTextStyles.captionMeta(colors.textSecondary)),
        ],
      ),
    );
  }
}
