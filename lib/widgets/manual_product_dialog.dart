import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/catalog_product.dart';
import '../models/store_product.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';

/// Opens the POS manual product creation dialog and persists to SQLite.
Future<StoreProduct?> showAddManualProductDialog(
  BuildContext context, {
  String initialName = '',
  String initialSku = '',
  CatalogProduct? catalogProduct,
  bool addToCart = true,
}) {
  final storeProvider = context.read<StoreProvider>();
  final cartProvider = addToCart ? context.read<CartProvider>() : null;

  return showDialog<StoreProduct?>(
    context: context,
    builder: (_) => _AddManualProductDialog(
      initialName: initialName,
      initialSku: initialSku,
      catalogProduct: catalogProduct,
      storeProvider: storeProvider,
      cartProvider: cartProvider,
    ),
  );
}

class _AddManualProductDialog extends StatefulWidget {
  const _AddManualProductDialog({
    required this.initialName,
    required this.initialSku,
    required this.catalogProduct,
    required this.storeProvider,
    required this.cartProvider,
  });

  final String initialName;
  final String initialSku;
  final CatalogProduct? catalogProduct;
  final StoreProvider storeProvider;
  final CartProvider? cartProvider;

  @override
  State<_AddManualProductDialog> createState() =>
      _AddManualProductDialogState();
}

class _AddManualProductDialogState extends State<_AddManualProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  final _priceController = TextEditingController();
  late final TextEditingController _skuController;
  final _unitController = TextEditingController(text: 'pcs');
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _skuController = TextEditingController(text: widget.initialSku);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _skuController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final price = parseRupiah(_priceController.text)!;
    final linkedCatalog = widget.catalogProduct;
    final saved = linkedCatalog != null
        ? await widget.storeProvider.importOrUpdateProduct(
            catalogProduct: linkedCatalog,
            salePrice: price,
            unitLabel: _unitController.text.trim().isEmpty
                ? 'pcs'
                : _unitController.text.trim(),
            sku: _skuController.text.trim(),
          )
        : await widget.storeProvider.createManualProduct(
            name: _nameController.text,
            salePrice: price,
            sku: _skuController.text,
            unitLabel: _unitController.text,
          );
    widget.cartProvider?.addProduct(saved);
    if (!mounted) return;
    Navigator.of(context).pop(saved);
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
        'Tambah Barang Manual',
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
                'Nama Barang',
                style: AppTextStyles.captionMeta(
                  colors.textPrimary,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              TextFormField(
                key: const ValueKey('manual_product_name_field'),
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'Contoh: Es Batu Kristal',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama barang wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Harga Jual (Rp)',
                          style: AppTextStyles.captionMeta(
                            colors.textPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextFormField(
                          key: const ValueKey('manual_product_price_field'),
                          controller: _priceController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: AppTextStyles.bodyPrice(colors.textPrimary),
                          decoration: const InputDecoration(hintText: '5000'),
                          validator: (value) {
                            final parsed = parseRupiah(value ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Harga > Rp0.';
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Satuan',
                          style: AppTextStyles.captionMeta(
                            colors.textPrimary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        TextFormField(
                          key: const ValueKey('manual_product_unit_field'),
                          controller: _unitController,
                          decoration: const InputDecoration(hintText: 'pcs'),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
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
                'Barcode / SKU (Opsional)',
                style: AppTextStyles.captionMeta(
                  colors.textPrimary,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              TextFormField(
                key: const ValueKey('manual_product_sku_field'),
                controller: _skuController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  hintText: 'Otomatis jika dikosongkan',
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
                    : () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.textPrimary,
                ),
                child: const Text('Batal'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                key: const ValueKey('manual_product_save_button'),
                onPressed: _isSaving ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: colors.actionGreen,
                  foregroundColor: colors.onActionGreen,
                  minimumSize: const Size(0, 48),
                ),
                child: const Text('Simpan & Tambah'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
