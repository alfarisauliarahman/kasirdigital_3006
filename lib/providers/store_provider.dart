import 'package:flutter/foundation.dart';

import '../models/catalog_product.dart';
import '../models/store_product.dart';
import '../services/database_service.dart';

/// Manages the active user's local SQLite store product inventory.
class StoreProvider extends ChangeNotifier {
  StoreProvider({
    required this._db,
    required this._ownerUid,
  });

  final LocalDatabaseRepository _db;
  final String _ownerUid;

  List<StoreProduct> _items = const [];
  String _searchQuery = '';
  bool _isLoading = false;
  String? _errorMessage;
  bool _disposed = false;
  int _loadGeneration = 0;

  List<StoreProduct> get items => List.unmodifiable(_items);
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<StoreProduct> get filteredItems {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_items);
    return List.unmodifiable(
      _items.where(
        (product) =>
            product.name.toLowerCase().contains(q) ||
            product.sku.toLowerCase().contains(q),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads all store products owned by the active user from SQLite.
  Future<void> load() async {
    final gen = ++_loadGeneration;
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final loaded = await _db.listStoreProducts(_ownerUid);
      if (_disposed || gen != _loadGeneration) return;
      _items = loaded;
      _isLoading = false;
      _errorMessage = null;
      _safeNotify();
    } catch (_) {
      if (_disposed || gen != _loadGeneration) return;
      _isLoading = false;
      _errorMessage = 'Gagal memuat produk toko.';
      _safeNotify();
    }
  }

  /// Updates the in-memory store search filter.
  void setSearchQuery(String query) {
    final trimmed = query.trim();
    if (_searchQuery == trimmed) return;
    _searchQuery = trimmed;
    _safeNotify();
  }

  /// Finds an already-imported store product matching [catalogId], if loaded.
  StoreProduct? findByCatalogId(String catalogId) {
    for (final product in _items) {
      if (product.catalogProductId == catalogId) {
        return product;
      }
    }
    return null;
  }

  /// Finds a loaded store product matching barcode / [rawSku], if present.
  StoreProduct? findBySku(String rawSku) {
    final trimmed = rawSku.trim().toLowerCase();
    if (trimmed.isEmpty) return null;
    for (final product in _items) {
      if (product.sku.trim().toLowerCase() == trimmed) {
        return product;
      }
    }
    final normalized = trimmed.replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (normalized.isEmpty) return null;
    final strippedQuery = normalized.replaceFirst(RegExp(r'^0+'), '');
    for (final product in _items) {
      final candidate = product.sku
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]'), '');
      if (candidate == normalized) {
        return product;
      }
      if (strippedQuery.isNotEmpty &&
          RegExp(r'^\d+$').hasMatch(normalized) &&
          RegExp(r'^\d+$').hasMatch(candidate)) {
        final strippedCandidate = candidate.replaceFirst(RegExp(r'^0+'), '');
        if (strippedCandidate == strippedQuery) {
          return product;
        }
      }
    }
    return null;
  }

  /// Creates and persists a manual store product not originating from online catalog.
  Future<StoreProduct> createManualProduct({
    required String name,
    required int salePrice,
    String sku = '',
    String unitLabel = 'pcs',
    String? categoryKey,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Must not be empty');
    }
    if (salePrice <= 0) {
      throw ArgumentError.value(salePrice, 'salePrice', 'Must be positive');
    }
    final trimmedUnit = unitLabel.trim().isEmpty ? 'pcs' : unitLabel.trim();
    final now = DateTime.now().toUtc();
    final resolvedSku = sku.trim().isEmpty
        ? 'MNL-${(now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0')}'
        : sku.trim();

    final draft = StoreProduct(
      ownerUid: _ownerUid,
      catalogProductId: 'manual-${now.microsecondsSinceEpoch}',
      sku: resolvedSku,
      name: trimmedName,
      salePrice: salePrice,
      unitLabel: trimmedUnit,
      categoryKey: categoryKey,
      createdAt: now,
      updatedAt: now,
    );

    final saved = await _db.saveStoreProduct(draft);
    if (!_disposed) {
      _upsertInMemory(saved);
      _safeNotify();
    }
    return saved;
  }

  /// Imports a catalog product into the user's store or updates it if present.
  Future<StoreProduct> importOrUpdateProduct({
    required CatalogProduct catalogProduct,
    required int salePrice,
    required String unitLabel,
    String? sku,
  }) async {
    if (salePrice <= 0) {
      throw ArgumentError.value(salePrice, 'salePrice', 'Must be positive');
    }
    final trimmedUnit = unitLabel.trim();
    if (trimmedUnit.isEmpty) {
      throw ArgumentError.value(unitLabel, 'unitLabel', 'Must not be empty');
    }

    final existing =
        findByCatalogId(catalogProduct.id) ??
        await _db.findStoreProductByCatalogId(_ownerUid, catalogProduct.id);
    final resolvedSku = (sku != null && sku.trim().isNotEmpty)
        ? sku.trim()
        : catalogProduct.sku;

    final now = DateTime.now().toUtc();
    final draft = existing != null
        ? existing.copyWith(
            sku: resolvedSku,
            name: catalogProduct.name,
            referencePrice: catalogProduct.price,
            salePrice: salePrice,
            unitLabel: trimmedUnit,
            quantityLabel: catalogProduct.primaryQuantityText,
            clearQuantityLabel: catalogProduct.primaryQuantityText == null,
            imageUrl: catalogProduct.imageUrl,
            clearImageUrl: catalogProduct.imageUrl == null,
            categoryKey: catalogProduct.categoryKey,
            clearCategoryKey: catalogProduct.categoryKey == null,
            updatedAt: now,
          )
        : StoreProduct(
            ownerUid: _ownerUid,
            catalogProductId: catalogProduct.id,
            sku: resolvedSku,
            name: catalogProduct.name,
            referencePrice: catalogProduct.price,
            salePrice: salePrice,
            unitLabel: trimmedUnit,
            quantityLabel: catalogProduct.primaryQuantityText,
            imageUrl: catalogProduct.imageUrl,
            categoryKey: catalogProduct.categoryKey,
            createdAt: now,
            updatedAt: now,
          );

    final saved = await _db.saveStoreProduct(draft);
    if (!_disposed) {
      _upsertInMemory(saved);
      _safeNotify();
    }
    return saved;
  }

  /// Updates an existing store product's sale price, unit label, and optional SKU.
  Future<StoreProduct> updateProduct(
    StoreProduct product, {
    required int salePrice,
    required String unitLabel,
    String? sku,
  }) async {
    if (salePrice <= 0) {
      throw ArgumentError.value(salePrice, 'salePrice', 'Must be positive');
    }
    final trimmedUnit = unitLabel.trim();
    if (trimmedUnit.isEmpty) {
      throw ArgumentError.value(unitLabel, 'unitLabel', 'Must not be empty');
    }

    final updated = product.copyWith(
      sku: sku != null ? sku.trim() : product.sku,
      salePrice: salePrice,
      unitLabel: trimmedUnit,
      updatedAt: DateTime.now().toUtc(),
    );
    final saved = await _db.saveStoreProduct(updated);
    if (!_disposed) {
      _upsertInMemory(saved);
      _safeNotify();
    }
    return saved;
  }

  /// Deletes a store product by local [id] without affecting past receipts.
  Future<void> deleteProduct(int id) async {
    await _db.deleteStoreProduct(_ownerUid, id);
    if (!_disposed) {
      _items = _items.where((item) => item.id != id).toList(growable: false);
      _safeNotify();
    }
  }

  void _upsertInMemory(StoreProduct saved) {
    final next = _items.where((item) => item.id != saved.id).toList();
    next.insert(0, saved);
    _items = List.unmodifiable(next);
  }
}
