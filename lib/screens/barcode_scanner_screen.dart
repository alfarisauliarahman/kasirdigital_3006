import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../models/catalog_product.dart';
import '../models/store_product.dart';
import '../providers/cart_provider.dart';
import '../providers/store_provider.dart';
import '../services/catalog_api_service.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/scanner_beep.dart';
import '../widgets/circular_icon_button.dart';
import '../widgets/manual_product_dialog.dart';
import '../widgets/receipt_dashed_divider.dart';

/// Live camera barcode scanner matching Figma `02d` (mobile) & `T7` (tablet).
///
/// When [lookupOnly] is true, scanning returns the detected barcode string via
/// `Navigator.pop(context, code)` instead of adding products directly to cart.
class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({
    super.key,
    this.lookupOnly = false,
    this.cameraBuilder,
  });

  final bool lookupOnly;
  final Widget Function(
    BuildContext context,
    void Function(String code) onDetect,
  )?
  cameraBuilder;

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  MobileScannerController? _scannerController;
  bool _torchOn = false;
  String? _lastScannedCode;
  DateTime? _lastScanAt;

  StoreProduct? _lastMatchedProduct;
  CatalogProduct? _pendingCatalogProduct;
  String? _missingSku;
  String? _searchingSku;
  String? _lastRawCode;
  bool _isLookingUpOnline = false;
  bool _didPopLookup = false;

  @override
  void initState() {
    super.initState();
    if (widget.cameraBuilder == null) {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        formats: const [
          BarcodeFormat.ean13,
          BarcodeFormat.ean8,
          BarcodeFormat.upcA,
          BarcodeFormat.upcE,
          BarcodeFormat.code128,
          BarcodeFormat.code39,
        ],
      );
    }
  }

  @override
  void dispose() {
    _scannerController?.dispose();
    super.dispose();
  }

  void _handleBarcodeString(String rawCode) {
    final code = rawCode.trim();
    if (code.isEmpty) return;

    final now = DateTime.now();
    if (_lastScannedCode == code &&
        _lastScanAt != null &&
        now.difference(_lastScanAt!) < const Duration(milliseconds: 1400)) {
      return;
    }
    _lastScannedCode = code;
    _lastScanAt = now;

    if (widget.lookupOnly) {
      if (_didPopLookup) return;
      _didPopLookup = true;
      unawaited(HapticFeedback.lightImpact());
      unawaited(playScannerBeep());
      Navigator.of(context).pop(code);
      return;
    }

    final store = context.read<StoreProvider>();
    final cart = context.read<CartProvider>();
    final match = store.findBySku(code);

    if (match != null && match.id != null) {
      cart.addProduct(match);
      unawaited(HapticFeedback.mediumImpact());
      unawaited(playScannerBeep());
      setState(() {
        _isLookingUpOnline = false;
        _searchingSku = null;
        _lastMatchedProduct = match;
        _pendingCatalogProduct = null;
        _missingSku = null;
        _lastRawCode = code;
      });
    } else {
      unawaited(HapticFeedback.selectionClick());
      setState(() {
        _isLookingUpOnline = true;
        _searchingSku = code;
        _lastMatchedProduct = null;
        _pendingCatalogProduct = null;
        _missingSku = null;
        _lastRawCode = code;
      });
      _lookupOnlineBarcode(code, store, cart);
    }
  }

  String _stripLeadingZerosDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    return digits.replaceFirst(RegExp(r'^0+'), '');
  }

  bool _isSameBarcode(String a, String b) {
    final normA = a.trim().toLowerCase();
    final normB = b.trim().toLowerCase();
    if (normA == normB) return true;
    final strippedA = _stripLeadingZerosDigits(a);
    final strippedB = _stripLeadingZerosDigits(b);
    return strippedA.isNotEmpty && strippedA == strippedB;
  }

  Future<void> _lookupOnlineBarcode(
    String code,
    StoreProvider store,
    CartProvider cart,
  ) async {
    CatalogProduct? matched;

    try {
      final api = context.read<CatalogApi>();
      final results = await api.searchProducts(code);
      if (!mounted || _searchingSku != code) return;
      for (final candidate in results) {
        if (_isSameBarcode(candidate.sku, code)) {
          matched = candidate;
          break;
        }
      }
    } catch (_) {
      // Fall through to Open Food Facts fallback or missing prompt.
    }

    if (matched == null && widget.cameraBuilder == null) {
      matched = await _fetchOpenFoodFactsProduct(code);
      if (!mounted || _searchingSku != code) return;
    }

    if (!mounted || _searchingSku != code) return;

    if (matched == null) {
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _isLookingUpOnline = false;
        _searchingSku = null;
        _lastMatchedProduct = null;
        _pendingCatalogProduct = null;
        _missingSku = code;
        _lastRawCode = code;
      });
      return;
    }

    if (matched.price > 0) {
      final saved = await store.importOrUpdateProduct(
        catalogProduct: matched,
        salePrice: matched.price,
        unitLabel: 'pcs',
      );
      cart.addProduct(saved);
      if (!mounted || _searchingSku != code) return;
      unawaited(HapticFeedback.mediumImpact());
      unawaited(playScannerBeep());
      setState(() {
        _isLookingUpOnline = false;
        _searchingSku = null;
        _lastMatchedProduct = saved;
        _pendingCatalogProduct = null;
        _missingSku = null;
        _lastRawCode = code;
      });
      return;
    }

    unawaited(HapticFeedback.lightImpact());
    unawaited(playScannerBeep());
    setState(() {
      _isLookingUpOnline = false;
      _searchingSku = null;
      _pendingCatalogProduct = matched;
      _missingSku = null;
      _lastMatchedProduct = null;
      _lastRawCode = code;
    });
  }

  Future<CatalogProduct?> _fetchOpenFoodFactsProduct(String code) async {
    final cleanCode = code.trim();
    if (!RegExp(r'^\d{8,14}$').hasMatch(cleanCode)) return null;
    final candidates = <String>[
      cleanCode,
      if (cleanCode.length == 12) '0$cleanCode',
    ];
    final client = http.Client();
    try {
      for (final candidateCode in candidates) {
        final uri = Uri.https(
          'world.openfoodfacts.org',
          '/api/v2/product/$candidateCode.json',
          const {'fields': 'code,product_name,brands,quantity,image_url'},
        );
        final response = await client
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) continue;
        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic> || decoded['status'] != 1) {
          continue;
        }
        final rawProduct = decoded['product'];
        if (rawProduct is! Map<String, dynamic>) continue;
        final rawName = (rawProduct['product_name'] ?? '').toString().trim();
        final rawBrand = (rawProduct['brands'] ?? '')
            .toString()
            .split(',')
            .first
            .trim();
        final rawQty = (rawProduct['quantity'] ?? '').toString().trim();
        final rawImg = (rawProduct['image_url'] ?? '').toString().trim();
        if (rawName.isEmpty) continue;

        final fullName =
            (rawBrand.isNotEmpty &&
                !rawName.toLowerCase().contains(rawBrand.toLowerCase()) &&
                rawName.length <= 24)
            ? '$rawBrand $rawName'
            : rawName;
        return CatalogProduct(
          id: 'off-$cleanCode',
          sku: cleanCode,
          name: fullName,
          price: 0,
          currency: 'IDR',
          quantityText: rawQty.isEmpty ? const [] : <String>[rawQty],
          imageUrl: rawImg.startsWith('http') ? rawImg : null,
        );
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<void> _toggleTorch() async {
    final controller = _scannerController;
    if (controller == null) {
      setState(() => _torchOn = !_torchOn);
      return;
    }
    try {
      await controller.toggleTorch();
      if (!mounted) return;
      setState(() => _torchOn = !_torchOn);
    } catch (_) {
      // Ignore torch toggle failures on devices or emulators without flash.
    }
  }

  Future<void> _openManualSkuDialog() async {
    final entered = await showDialog<String>(
      context: context,
      builder: (_) => _ManualSkuDialog(lookupOnly: widget.lookupOnly),
    );
    if (entered != null && entered.isNotEmpty && mounted) {
      _lastScanAt = null;
      _handleBarcodeString(entered);
    }
  }

  Future<void> _createMissingProduct(
    String sku, {
    String initialName = '',
    CatalogProduct? catalogProduct,
  }) async {
    final created = await showAddManualProductDialog(
      context,
      initialName: initialName,
      initialSku: sku,
      catalogProduct: catalogProduct,
      addToCart: true,
    );
    if (created != null && mounted) {
      setState(() {
        _isLookingUpOnline = false;
        _searchingSku = null;
        _lastMatchedProduct = created;
        _pendingCatalogProduct = null;
        _missingSku = null;
        _lastRawCode = created.sku;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final cart = context.watch<CartProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF090E17),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isTablet = constraints.maxWidth >= 760 && !widget.lookupOnly;
          if (isTablet) {
            return _buildTabletLayout(colors, cart);
          }
          return _buildMobileLayout(colors, cart);
        },
      ),
    );
  }

  Widget _buildMobileLayout(AppColors colors, CartProvider cart) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          _buildDarkHeader(colors),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      widget.lookupOnly
                          ? 'Arahkan kamera ke barcode untuk cari katalog'
                          : 'Arahkan kamera ke barcode produk',
                      style: AppTextStyles.captionMeta(const Color(0xFFE2E8F0)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(child: _buildCameraReticle()),
                  if (_isLookingUpOnline ||
                      _lastMatchedProduct != null ||
                      _pendingCatalogProduct != null ||
                      _missingSku != null) ...[
                    const SizedBox(height: 14),
                    _buildScanFeedbackBanner(),
                  ],
                ],
              ),
            ),
          ),
          if (widget.lookupOnly)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const ValueKey('scanner_manual_sku_button'),
                    onPressed: _openManualSkuDialog,
                    icon: const Icon(Icons.keyboard_rounded, size: 18),
                    label: const Text('Ketik Barcode Manual'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF334155)),
                    ),
                  ),
                ),
              ),
            )
          else
            _buildMobileBottomSheet(colors, cart),
        ],
      ),
    );
  }

  Widget _buildTabletLayout(AppColors colors, CartProvider cart) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF111827),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF1F2937)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            _darkIconButton(
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Kembali',
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Kamera Barcode Aktif',
                                  style: AppTextStyles.titleCard(Colors.white),
                                ),
                                Text(
                                  'Arahkan ke barcode EAN-13 / QR',
                                  style: AppTextStyles.captionMeta(
                                    const Color(0xFF94A3B8),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            _darkChipButton(
                              key: const ValueKey('scanner_flash_button'),
                              icon: _torchOn
                                  ? Icons.flashlight_on_rounded
                                  : Icons.flashlight_off_rounded,
                              iconColor: const Color(0xFFFBBF24),
                              label: 'Flash',
                              onPressed: _toggleTorch,
                            ),
                            const SizedBox(width: 8),
                            _darkChipButton(
                              key: const ValueKey('scanner_manual_sku_button'),
                              icon: Icons.keyboard_rounded,
                              iconColor: Colors.white,
                              label: 'Input SKU',
                              onPressed: _openManualSkuDialog,
                            ),
                          ],
                        ),
                      ],
                    ),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: _buildCameraReticle(),
                        ),
                      ),
                    ),
                    if (_isLookingUpOnline ||
                        _lastMatchedProduct != null ||
                        _pendingCatalogProduct != null ||
                        _missingSku != null)
                      _buildScanFeedbackBanner(),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 356,
              child: _buildTabletTicketPane(colors, cart),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDarkHeader(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                _darkIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Kembali',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Scan Barcode',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.titleCard(Colors.white),
                      ),
                      Text(
                        'Mode Cepat · Deteksi Otomatis',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.captionMeta(
                          const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _darkIconButton(
                key: const ValueKey('scanner_flash_button'),
                icon: _torchOn
                    ? Icons.flashlight_on_rounded
                    : Icons.flashlight_off_rounded,
                iconColor: const Color(0xFFFBBF24),
                tooltip: 'Lampu Flash',
                onPressed: _toggleTorch,
              ),
              const SizedBox(width: 8),
              _darkChipButton(
                icon: Icons.keyboard_rounded,
                iconColor: Colors.white,
                label: 'SKU',
                onPressed: _openManualSkuDialog,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCameraReticle() {
    return AspectRatio(
      aspectRatio: 1.45,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF22C55E), width: 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (widget.cameraBuilder != null)
              widget.cameraBuilder!(context, _handleBarcodeString)
            else if (_scannerController != null)
              MobileScanner(
                controller: _scannerController,
                onDetect: (capture) {
                  for (final barcode in capture.barcodes) {
                    final raw = barcode.rawValue;
                    if (raw != null && raw.trim().isNotEmpty) {
                      _handleBarcodeString(raw);
                      break;
                    }
                  }
                },
                errorBuilder: (context, error) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_off_rounded,
                            size: 36,
                            color: Color(0xFF94A3B8),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Kamera tidak tersedia di perangkat ini',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyMain(Colors.white),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Gunakan tombol Ketik SKU untuk input barcode manual.',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.captionMeta(
                              const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 24,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Flexible(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xCC0F2E1D),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              _lastRawCode != null
                                  ? 'TERDETEKSI · $_lastRawCode'
                                  : 'EAN-13 · AUTO',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.captionMeta(
                                const Color(0xFF4ADE80),
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        Container(
                          width: 24,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      height: 2.5,
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          width: 24,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Container(
                          width: 24,
                          height: 4,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanFeedbackBanner() {
    if (_isLookingUpOnline && _searchingSku != null) {
      return Container(
        key: const ValueKey('scanner_searching_banner'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F294A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3B82F6)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF60A5FA),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Mencari barcode $_searchingSku di katalog online...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.captionMeta(
                  const Color(0xFFDBEAFE),
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final pending = _pendingCatalogProduct;
    if (pending != null) {
      final barcode = _lastRawCode ?? pending.sku;
      return Container(
        key: const ValueKey('scanner_online_found_banner'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F294A),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF60A5FA)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cloud_done_rounded,
              size: 20,
              color: Color(0xFF60A5FA),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    pending.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMain(
                      Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Barcode $barcode · Atur harga jual toko',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionMeta(const Color(0xFFBFDBFE)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: () => _createMissingProduct(
                barcode,
                initialName: pending.name,
                catalogProduct: pending,
              ),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFF3B82F6),
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('Atur Harga'),
            ),
          ],
        ),
      );
    }

    if (_missingSku != null) {
      final sku = _missingSku!;
      return Container(
        key: const ValueKey('scanner_missing_banner'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2D210B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFBBF24)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              size: 20,
              color: Color(0xFFFBBF24),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Barcode $sku belum ada di toko',
                    style: AppTextStyles.captionMeta(
                      Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Tambahkan manual agar siap dijual.',
                    style: AppTextStyles.captionMeta(const Color(0xFFFDE68A)),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => _createMissingProduct(sku),
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFFBBF24),
                foregroundColor: const Color(0xFF1E1B18),
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text('Tambah'),
            ),
          ],
        ),
      );
    }

    final matched = _lastMatchedProduct;
    if (matched == null) return const SizedBox.shrink();

    return Container(
      key: const ValueKey('scanner_matched_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F2E1D),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF22C55E)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 22,
            color: Color(0xFF4ADE80),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  matched.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodyMain(
                    Colors.white,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(
                  'SKU ${matched.sku} · ${formatRupiah(matched.salePrice)}',
                  style: AppTextStyles.captionMeta(const Color(0xFF86EFAC)),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFF22C55E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '+1 Masuk',
              style: AppTextStyles.captionMeta(
                const Color(0xFF052E16),
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileBottomSheet(AppColors colors, CartProvider cart) {
    final cartItems = cart.items.reversed.toList(growable: false);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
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
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Keranjang Aktif',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.titleCard(colors.textPrimary),
                        ),
                        Text(
                          '${cart.items.length} produk · ${cart.totalItems} pcs',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.captionMeta(
                            colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(cart.totalAmount),
                    style: AppTextStyles.titleScreen(colors.accentPrimary),
                  ),
                ],
              ),
              if (cartItems.isNotEmpty) ...[
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 176),
                  child: ListView.separated(
                    key: const ValueKey('scanner_mobile_cart_list'),
                    shrinkWrap: true,
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: cartItems.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) =>
                        _buildStepperRow(colors, cart, cartItems[index]),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  OutlinedButton.icon(
                    key: const ValueKey('scanner_manual_sku_button'),
                    onPressed: _openManualSkuDialog,
                    icon: const Icon(Icons.keyboard_rounded, size: 17),
                    label: const Text('Ketik SKU'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: colors.subtle,
                      foregroundColor: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      key: const ValueKey('scanner_done_button'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.check_circle_rounded, size: 18),
                      label: Text('Lanjut Kasir (${cart.totalItems} pcs)'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.actionGreen,
                        foregroundColor: colors.onActionGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepperRow(
    AppColors colors,
    CartProvider cart,
    CartItem item,
  ) {
    final id = item.storeProduct.id;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.borderDefault),
      ),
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
                  style: AppTextStyles.bodyMain(
                    colors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${formatRupiah(item.storeProduct.salePrice)} / ${item.storeProduct.unitLabel}',
                  style: AppTextStyles.captionMeta(colors.actionGreenText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: colors.subtle,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularQuickActionButton(
                  icon: Icons.remove_rounded,
                  iconSize: 14,
                  backgroundColor: colors.surface,
                  iconColor: colors.textPrimary,
                  tooltip: 'Kurangi',
                  onPressed: id == null ? null : () => cart.decrement(id),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    '${item.quantity}',
                    style: AppTextStyles.bodyPrice(colors.textPrimary),
                  ),
                ),
                CircularQuickActionButton(
                  icon: Icons.add_rounded,
                  iconSize: 14,
                  backgroundColor: colors.actionGreen,
                  iconColor: colors.onActionGreen,
                  tooltip: 'Tambah',
                  onPressed: id == null ? null : () => cart.increment(id),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatRupiah(item.subtotal),
            style: AppTextStyles.bodyPrice(colors.textPrimary),
          ),
        ],
      ),
    );
  }

  Widget _buildTabletTicketPane(AppColors colors, CartProvider cart) {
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
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: colors.subtle,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Struk Berjalan',
                      style: AppTextStyles.titleCard(colors.textPrimary),
                    ),
                    Text(
                      '${cart.items.length} produk · ${cart.totalItems} pcs',
                      style: AppTextStyles.captionMeta(colors.textSecondary),
                    ),
                  ],
                ),
                if (cart.items.isNotEmpty)
                  TextButton(
                    onPressed: cart.clear,
                    child: Text(
                      'Batal',
                      style: AppTextStyles.captionMeta(
                        colors.danger,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: cart.items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Scan barcode produk untuk menambahkan item ke struk.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyMain(colors.textSecondary),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) =>
                        _buildStepperRow(colors, cart, cart.items[index]),
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: colors.subtle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ReceiptDashedDivider(),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total Belanja',
                      style: AppTextStyles.bodyMain(colors.textSecondary),
                    ),
                    Text(
                      formatRupiah(cart.totalAmount),
                      style: AppTextStyles.titleScreen(colors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('scanner_done_button'),
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.check_circle_rounded, size: 18),
                  label: Text('Selesai Scan (${cart.totalItems} pcs)'),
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

  Widget _darkIconButton({
    Key? key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    Color iconColor = Colors.white,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: const Color(0xFF1E293B),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 19, color: iconColor),
          ),
        ),
      ),
    );
  }

  Widget _darkChipButton({
    Key? key,
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Material(
      key: key,
      color: const Color(0xFF1E293B),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: iconColor),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: AppTextStyles.captionMeta(
                    Colors.white,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ManualSkuDialog extends StatefulWidget {
  const _ManualSkuDialog({required this.lookupOnly});

  final bool lookupOnly;

  @override
  State<_ManualSkuDialog> createState() => _ManualSkuDialogState();
}

class _ManualSkuDialogState extends State<_ManualSkuDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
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
        'Input Kode Barcode / SKU',
        style: AppTextStyles.titleCard(colors.textPrimary),
      ),
      content: TextField(
        key: const ValueKey('scanner_manual_sku_field'),
        controller: _controller,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: const InputDecoration(
          hintText: 'Contoh: 8460479 atau 8991002105421',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const ValueKey('scanner_manual_sku_submit'),
          onPressed: _submit,
          child: Text(widget.lookupOnly ? 'Cari' : 'Tambahkan'),
        ),
      ],
    );
  }
}
