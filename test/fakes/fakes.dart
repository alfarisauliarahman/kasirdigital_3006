import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kasirdigital_3006/models/cart_item.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/models/sale_transaction.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/models/user_session.dart';
import 'package:kasirdigital_3006/services/auth_service.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';
import 'package:kasirdigital_3006/services/database_service.dart';
import 'package:kasirdigital_3006/services/preferences_service.dart';

/// In-memory configurable fake for [CatalogApi].
class FakeCatalogApi implements CatalogApi {
  FakeCatalogApi({
    Map<int, CatalogPage>? pages,
    List<CatalogCategory>? categories,
    Map<String, List<CatalogProduct>>? productsByCategory,
    List<CatalogProduct>? searchCatalog,
    this.onFetchPage,
    this.onFetchCategories,
    this.onFetchByCategory,
    this.onSearchProducts,
  }) : pages = Map<int, CatalogPage>.from(pages ?? const {}),
       categories = List<CatalogCategory>.from(categories ?? const []),
       productsByCategory = Map<String, List<CatalogProduct>>.from(
         productsByCategory ?? const {},
       ),
       searchCatalog = List<CatalogProduct>.from(searchCatalog ?? const []);

  final Map<int, CatalogPage> pages;
  List<CatalogCategory> categories;
  final Map<String, List<CatalogProduct>> productsByCategory;
  List<CatalogProduct> searchCatalog;

  Future<CatalogPage> Function(int page, int callNumber)? onFetchPage;
  Future<List<CatalogCategory>> Function(int callNumber)? onFetchCategories;
  Future<List<CatalogProduct>> Function(String categoryKey, int callNumber)?
  onFetchByCategory;
  Future<List<CatalogProduct>> Function(String query, int callNumber)?
  onSearchProducts;

  Object? fetchPageError;
  Object? fetchCategoriesError;
  Object? fetchByCategoryError;
  Object? searchError;

  int fetchPageCalls = 0;
  int fetchCategoriesCalls = 0;
  int fetchByCategoryCalls = 0;
  int searchCalls = 0;
  int clearSearchCacheCalls = 0;

  @override
  Future<CatalogPage> fetchPage(int page) async {
    fetchPageCalls++;
    final handler = onFetchPage;
    if (handler != null) {
      return handler(page, fetchPageCalls);
    }
    if (fetchPageError != null) {
      throw fetchPageError!;
    }
    final result = pages[page];
    if (result != null) {
      return result;
    }
    return CatalogPage(
      page: page,
      limit: 20,
      total: 0,
      totalPages: 0,
      nextPage: null,
      products: const [],
    );
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async {
    fetchCategoriesCalls++;
    final handler = onFetchCategories;
    if (handler != null) {
      return handler(fetchCategoriesCalls);
    }
    if (fetchCategoriesError != null) {
      throw fetchCategoriesError!;
    }
    return List.unmodifiable(categories);
  }

  @override
  Future<List<CatalogProduct>> fetchByCategory(String categoryKey) async {
    fetchByCategoryCalls++;
    final handler = onFetchByCategory;
    if (handler != null) {
      return handler(categoryKey, fetchByCategoryCalls);
    }
    if (fetchByCategoryError != null) {
      throw fetchByCategoryError!;
    }
    return List.unmodifiable(productsByCategory[categoryKey] ?? const []);
  }

  @override
  Future<List<CatalogProduct>> searchProducts(String query) async {
    searchCalls++;
    final handler = onSearchProducts;
    if (handler != null) {
      return handler(query, searchCalls);
    }
    if (searchError != null) {
      throw searchError!;
    }
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return const [];
    return List.unmodifiable(
      searchCatalog.where(
        (p) =>
            p.name.toLowerCase().contains(normalized) ||
            p.sku.toLowerCase().contains(normalized),
      ),
    );
  }

  @override
  Future<CatalogProduct?> lookupExternalBarcode(String code) async => null;

  @override
  void clearSearchCache() {
    clearSearchCacheCalls++;
  }
}

/// In-memory fake for [LocalDatabaseRepository] supporting failure injection.
class FakeLocalDatabaseRepository implements LocalDatabaseRepository {
  final List<StoreProduct> _products = [];
  final List<SaleTransaction> _sales = [];
  final Map<int, CatalogPage> _cachedPages = {};
  List<CatalogCategory> _cachedCategories = const [];
  int _nextProductId = 1;
  int _nextSaleId = 1;
  int _nextSaleItemId = 1;

  bool shouldFailListProducts = false;
  bool shouldFailSaveProduct = false;
  bool shouldFailSaveSale = false;
  bool shouldFailCatalogCache = false;
  Object? customSaveSaleError;

  int listStoreProductsCalls = 0;
  int saveStoreProductCalls = 0;
  int deleteStoreProductCalls = 0;
  int saveCashSaleCalls = 0;
  int listSalesByDateCalls = 0;
  int getReceiptCalls = 0;
  int saveCatalogPageCacheCalls = 0;
  int loadCatalogPageCacheCalls = 0;
  int saveCatalogCategoriesCacheCalls = 0;
  int loadCatalogCategoriesCacheCalls = 0;

  @override
  Future<List<StoreProduct>> listStoreProducts(
    String ownerUid, {
    String? query,
  }) async {
    listStoreProductsCalls++;
    if (shouldFailListProducts) {
      throw StateError('Simulated store product load failure');
    }
    final uid = ownerUid.trim();
    if (uid.isEmpty) return const [];
    final q = query?.trim().toLowerCase() ?? '';
    final filtered = _products.where((p) {
      if (p.ownerUid != uid) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q);
    }).toList();
    filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return List.unmodifiable(filtered);
  }

  @override
  Future<StoreProduct?> findStoreProductByCatalogId(
    String ownerUid,
    String catalogProductId,
  ) async {
    final uid = ownerUid.trim();
    for (final p in _products) {
      if (p.ownerUid == uid && p.catalogProductId == catalogProductId) {
        return p;
      }
    }
    return null;
  }

  @override
  Future<StoreProduct> saveStoreProduct(StoreProduct product) async {
    saveStoreProductCalls++;
    if (shouldFailSaveProduct) {
      throw StateError('Simulated saveStoreProduct failure');
    }
    final now = DateTime.now().toUtc();
    if (product.id != null) {
      final index = _products.indexWhere(
        (p) => p.id == product.id && p.ownerUid == product.ownerUid,
      );
      if (index < 0) {
        throw StateError('Store product not found for update');
      }
      final updated = product.copyWith(updatedAt: now);
      _products[index] = updated;
      return updated;
    }

    final existingIndex = _products.indexWhere(
      (p) =>
          p.ownerUid == product.ownerUid &&
          p.catalogProductId == product.catalogProductId,
    );
    if (existingIndex >= 0) {
      final existing = _products[existingIndex];
      final merged = existing.copyWith(
        sku: product.sku,
        name: product.name.trim(),
        referencePrice: product.referencePrice,
        clearReferencePrice: product.referencePrice == null,
        salePrice: product.salePrice,
        unitLabel: product.unitLabel.trim(),
        quantityLabel: product.quantityLabel,
        clearQuantityLabel: product.quantityLabel == null,
        imageUrl: product.imageUrl,
        clearImageUrl: product.imageUrl == null,
        categoryKey: product.categoryKey,
        clearCategoryKey: product.categoryKey == null,
        updatedAt: now,
      );
      _products[existingIndex] = merged;
      return merged;
    }

    final inserted = product.copyWith(
      id: _nextProductId++,
      name: product.name.trim(),
      unitLabel: product.unitLabel.trim(),
      updatedAt: now,
    );
    _products.add(inserted);
    return inserted;
  }

  @override
  Future<void> deleteStoreProduct(String ownerUid, int id) async {
    deleteStoreProductCalls++;
    _products.removeWhere((p) => p.ownerUid == ownerUid && p.id == id);
  }

  @override
  Future<SaleTransaction> saveCashSale({
    required String ownerUid,
    required List<CartItem> items,
    required int amountPaid,
    DateTime? now,
  }) async {
    saveCashSaleCalls++;
    if (shouldFailSaveSale) {
      throw customSaveSaleError ?? StateError('Simulated saveCashSale failure');
    }
    final uid = ownerUid.trim();
    if (uid.isEmpty) {
      throw ArgumentError.value(ownerUid, 'ownerUid', 'Must not be empty');
    }
    if (items.isEmpty) {
      throw ArgumentError('Cart items cannot be empty');
    }
    var total = 0;
    for (final item in items) {
      total += item.subtotal;
    }
    if (amountPaid < total) {
      throw ArgumentError('Amount paid cannot be less than total');
    }

    final txId = _nextSaleId++;
    final createdAt = (now ?? DateTime.now()).toLocal();
    final savedItems = items.map((cartItem) {
      final p = cartItem.storeProduct;
      return SaleItem(
        id: _nextSaleItemId++,
        transactionId: txId,
        storeProductId: p.id,
        catalogProductId: p.catalogProductId,
        nameSnapshot: p.name,
        skuSnapshot: p.sku,
        unitLabelSnapshot: p.unitLabel,
        unitPrice: p.salePrice,
        quantity: cartItem.quantity,
        subtotal: cartItem.subtotal,
      );
    }).toList();

    final tx = SaleTransaction(
      id: txId,
      ownerUid: uid,
      createdAt: createdAt,
      total: total,
      amountPaid: amountPaid,
      changeAmount: amountPaid - total,
      items: List.unmodifiable(savedItems),
    );
    _sales.add(tx);
    return tx;
  }

  @override
  Future<List<SaleTransaction>> listSalesByDate(
    String ownerUid,
    DateTime localDate,
  ) async {
    listSalesByDateCalls++;
    final uid = ownerUid.trim();
    final start = DateTime(localDate.year, localDate.month, localDate.day);
    final end = DateTime(localDate.year, localDate.month, localDate.day + 1);
    final result = _sales.where((sale) {
      if (sale.ownerUid != uid) return false;
      final local = sale.createdAt.toLocal();
      return !local.isBefore(start) && local.isBefore(end);
    }).toList();
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(result);
  }

  @override
  Future<SaleTransaction?> getReceipt(String ownerUid, int saleId) async {
    getReceiptCalls++;
    final uid = ownerUid.trim();
    for (final sale in _sales) {
      if (sale.ownerUid == uid && sale.id == saleId) {
        return sale;
      }
    }
    return null;
  }

  @override
  Future<void> saveCatalogPageCache(CatalogPage page) async {
    saveCatalogPageCacheCalls++;
    if (shouldFailCatalogCache) {
      throw StateError('Simulated saveCatalogPageCache failure');
    }
    _cachedPages[page.page] = page;
  }

  @override
  Future<CatalogPage?> loadCatalogPageCache(int page) async {
    loadCatalogPageCacheCalls++;
    if (shouldFailCatalogCache) {
      throw StateError('Simulated loadCatalogPageCache failure');
    }
    return _cachedPages[page];
  }

  @override
  Future<void> saveCatalogCategoriesCache(
    List<CatalogCategory> categories,
  ) async {
    saveCatalogCategoriesCacheCalls++;
    if (shouldFailCatalogCache) {
      throw StateError('Simulated saveCatalogCategoriesCache failure');
    }
    _cachedCategories = List.unmodifiable(categories);
  }

  @override
  Future<List<CatalogCategory>> loadCatalogCategoriesCache() async {
    loadCatalogCategoriesCacheCalls++;
    if (shouldFailCatalogCache) {
      throw StateError('Simulated loadCatalogCategoriesCache failure');
    }
    return _cachedCategories;
  }
}

/// Broadcast stream fake for [AuthService].
class FakeAuthService implements AuthService {
  FakeAuthService({
    UserSession? initialSession,
    this.isFirebaseConfigured = true,
  }) : _currentSession = initialSession;

  final StreamController<UserSession?> _controller =
      StreamController<UserSession?>.broadcast();

  UserSession? _currentSession;
  @override
  bool isFirebaseConfigured;

  Object? signInError;
  Object? registerError;
  int signInCalls = 0;
  int registerCalls = 0;
  int signOutCalls = 0;

  UserSession? get currentSession => _currentSession;

  void emit(UserSession? session) {
    _currentSession = session;
    if (!_controller.isClosed) {
      _controller.add(session);
    }
  }

  @override
  Stream<UserSession?> authStateChanges() async* {
    yield _currentSession;
    yield* _controller.stream;
  }

  @override
  Future<UserSession> signIn(String email, String password) async {
    signInCalls++;
    if (signInError != null) {
      throw signInError!;
    }
    final session = UserSession(uid: 'fake-${email.trim()}', email: email.trim());
    emit(session);
    return session;
  }

  @override
  Future<UserSession> register(String email, String password) async {
    registerCalls++;
    if (registerError != null) {
      throw registerError!;
    }
    final session = UserSession(uid: 'fake-${email.trim()}', email: email.trim());
    emit(session);
    return session;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    emit(null);
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

/// In-memory fake for [PreferencesStore].
class FakePreferencesStore implements PreferencesStore {
  FakePreferencesStore({
    this.themeMode = ThemeMode.system,
    this.storeName = SharedPreferencesStore.defaultStoreName,
  });

  ThemeMode themeMode;
  String storeName;
  bool shouldFail = false;

  int loadThemeModeCalls = 0;
  int saveThemeModeCalls = 0;
  int loadStoreNameCalls = 0;
  int saveStoreNameCalls = 0;

  @override
  Future<ThemeMode> loadThemeMode() async {
    loadThemeModeCalls++;
    if (shouldFail) throw StateError('Simulated loadThemeMode error');
    return themeMode;
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    saveThemeModeCalls++;
    if (shouldFail) throw StateError('Simulated saveThemeMode error');
    themeMode = mode;
  }

  @override
  Future<String> loadStoreName() async {
    loadStoreNameCalls++;
    if (shouldFail) throw StateError('Simulated loadStoreName error');
    return storeName;
  }

  @override
  Future<void> saveStoreName(String name) async {
    saveStoreNameCalls++;
    if (shouldFail) throw StateError('Simulated saveStoreName error');
    final trimmed = name.trim();
    storeName = trimmed.isEmpty
        ? SharedPreferencesStore.defaultStoreName
        : trimmed;
  }
}
