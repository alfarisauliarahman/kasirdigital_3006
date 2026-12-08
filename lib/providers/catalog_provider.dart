import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/catalog_product.dart';
import '../services/catalog_api_service.dart';
import '../services/database_service.dart';

/// UI state classification for the online catalog screen.
enum CatalogStatus { loading, data, empty, error }

/// Manages paginated browsing, category filtering, offline cache fallback, and search.
class CatalogProvider extends ChangeNotifier {
  CatalogProvider(this._api, {LocalDatabaseRepository? cacheRepository})
    : _cache = cacheRepository;

  final CatalogApi _api;
  final LocalDatabaseRepository? _cache;

  CatalogStatus _status = CatalogStatus.loading;
  List<CatalogProduct> _items = const [];
  List<CatalogCategory> _categories = const [];
  String? _selectedCategoryKey;
  String _searchQuery = '';
  String? _errorMessage;
  bool _canRetry = false;
  bool _isLoadingMore = false;
  String? _loadMoreError;
  int? _nextPage;
  bool _isOfflineCache = false;
  String? _offlineNotice;

  int _generation = 0;
  Timer? _searchDebounce;
  bool _disposed = false;

  CatalogStatus get status => _status;
  List<CatalogProduct> get items => List.unmodifiable(_items);
  List<CatalogCategory> get categories => List.unmodifiable(_categories);
  String? get selectedCategoryKey => _selectedCategoryKey;
  String get searchQuery => _searchQuery;
  String? get errorMessage => _errorMessage;
  bool get canRetry => _canRetry;
  bool get isLoadingMore => _isLoadingMore;
  String? get loadMoreError => _loadMoreError;
  bool get isOfflineCache => _isOfflineCache;
  String? get offlineNotice => _offlineNotice;
  bool get hasMore =>
      _nextPage != null &&
      !_isOfflineCache &&
      _selectedCategoryKey == null &&
      _searchQuery.isEmpty;

  @override
  void dispose() {
    _disposed = true;
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads initial catalog categories (best-effort) and first page of items.
  Future<void> loadInitial({bool allowCacheFallback = true}) async {
    _searchDebounce?.cancel();
    final gen = ++_generation;

    _status = CatalogStatus.loading;
    _isOfflineCache = false;
    _offlineNotice = null;
    _errorMessage = null;
    _canRetry = false;
    _isLoadingMore = false;
    _loadMoreError = null;
    _nextPage = null;
    _safeNotify();

    // Load categories best-effort so category failures do not block products.
    if (_categories.isEmpty) {
      _loadCategoriesBestEffort(gen);
    }

    if (_searchQuery.isNotEmpty) {
      await _fetchSearchWithGeneration(gen, _searchQuery);
      return;
    }

    if (_selectedCategoryKey != null) {
      await _fetchCategoryWithGeneration(gen, _selectedCategoryKey!);
      return;
    }

    await _fetchPageOneWithGeneration(
      gen,
      allowCacheFallback: allowCacheFallback,
    );
  }

  Future<void> _loadCategoriesBestEffort(int gen) async {
    try {
      final fetched = await _api.fetchCategories();
      if (_disposed || gen != _generation) return;
      _categories = fetched;
      _safeNotify();

      if (_cache != null && fetched.isNotEmpty) {
        try {
          await _cache.saveCatalogCategoriesCache(fetched);
        } catch (_) {
          // Cache write errors must not disrupt catalog display.
        }
      }
    } catch (_) {
      if (_categories.isEmpty && _cache != null) {
        try {
          final cached = await _cache.loadCatalogCategoriesCache();
          if (_disposed || gen != _generation || cached.isEmpty) return;
          _categories = cached;
          _safeNotify();
        } catch (_) {
          // Categories are optional metadata for filtering.
        }
      }
    }
  }

  Future<bool> _tryServeCachedPageOne(int gen, String notice) async {
    final cache = _cache;
    if (cache == null) return false;
    try {
      final cached = await cache.loadCatalogPageCache(1);
      if (_disposed || gen != _generation) return true;
      if (cached == null || cached.products.isEmpty) return false;

      _items = cached.products;
      _nextPage = null;
      _status = CatalogStatus.data;
      _isOfflineCache = true;
      _offlineNotice = notice;
      _errorMessage = null;
      _canRetry = true;
      _safeNotify();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _fetchPageOneWithGeneration(
    int gen, {
    required bool allowCacheFallback,
  }) async {
    try {
      final page = await _api.fetchPage(1);
      if (_disposed || gen != _generation) return;

      _items = page.products;
      _nextPage = page.nextPage;
      _status = _items.isEmpty ? CatalogStatus.empty : CatalogStatus.data;
      _isOfflineCache = false;
      _offlineNotice = null;
      _errorMessage = null;
      _canRetry = false;
      _safeNotify();

      if (page.products.isNotEmpty && _cache != null) {
        try {
          await _cache.saveCatalogPageCache(page);
        } catch (_) {
          // Ignore cache write errors so online browsing continues normally.
        }
      }
    } on CatalogApiException catch (e) {
      if (_disposed || gen != _generation) return;
      if (allowCacheFallback && await _tryServeCachedPageOne(gen, e.message)) {
        return;
      }
      if (_disposed || gen != _generation) return;
      _items = const [];
      _nextPage = null;
      _isOfflineCache = false;
      _offlineNotice = null;
      _status = CatalogStatus.error;
      _errorMessage = e.message;
      _canRetry = e.retryable;
      _safeNotify();
    } catch (_) {
      if (_disposed || gen != _generation) return;
      if (allowCacheFallback &&
          await _tryServeCachedPageOne(
            gen,
            'Koneksi gagal. Menampilkan katalog tersimpan.',
          )) {
        return;
      }
      if (_disposed || gen != _generation) return;
      _items = const [];
      _nextPage = null;
      _isOfflineCache = false;
      _offlineNotice = null;
      _status = CatalogStatus.error;
      _errorMessage = 'Terjadi kesalahan saat memuat katalog.';
      _canRetry = true;
      _safeNotify();
    }
  }

  Future<void> _fetchCategoryWithGeneration(int gen, String categoryKey) async {
    try {
      final products = await _api.fetchByCategory(categoryKey);
      if (_disposed || gen != _generation) return;

      _items = products;
      _nextPage = null;
      _status = _items.isEmpty ? CatalogStatus.empty : CatalogStatus.data;
      _errorMessage = null;
      _canRetry = false;
      _safeNotify();
    } on CatalogApiException catch (e) {
      if (_disposed || gen != _generation) return;
      _items = const [];
      _nextPage = null;
      _status = CatalogStatus.error;
      _errorMessage = e.message;
      _canRetry = e.retryable;
      _safeNotify();
    } catch (_) {
      if (_disposed || gen != _generation) return;
      _items = const [];
      _nextPage = null;
      _status = CatalogStatus.error;
      _errorMessage = 'Terjadi kesalahan saat memuat kategori katalog.';
      _canRetry = true;
      _safeNotify();
    }
  }

  Future<void> _fetchSearchWithGeneration(int gen, String query) async {
    try {
      var products = await _api.searchProducts(query);
      if (_disposed || gen != _generation) return;

      if (_selectedCategoryKey != null) {
        products = products
            .where((p) => p.categoryKey == _selectedCategoryKey)
            .toList(growable: false);
      }

      _items = products;
      _nextPage = null;
      _status = _items.isEmpty ? CatalogStatus.empty : CatalogStatus.data;
      _errorMessage = null;
      _canRetry = false;
      _safeNotify();
    } on CatalogApiException catch (e) {
      if (_disposed || gen != _generation) return;
      _items = const [];
      _nextPage = null;
      _status = CatalogStatus.error;
      _errorMessage = e.message;
      _canRetry = e.retryable;
      _safeNotify();
    } catch (_) {
      if (_disposed || gen != _generation) return;
      _items = const [];
      _nextPage = null;
      _status = CatalogStatus.error;
      _errorMessage = 'Terjadi kesalahan saat mencari katalog.';
      _canRetry = true;
      _safeNotify();
    }
  }

  /// Loads the next page when browsing unfiltered catalog items.
  Future<void> loadMore() async {
    if (!hasMore || _isLoadingMore || _status == CatalogStatus.loading) {
      return;
    }

    final targetPage = _nextPage!;
    final gen = _generation;

    _isLoadingMore = true;
    _loadMoreError = null;
    _safeNotify();

    try {
      final page = await _api.fetchPage(targetPage);
      if (_disposed || gen != _generation) return;

      final existingIds = _items.map((p) => p.id).toSet();
      final merged = List<CatalogProduct>.of(_items);
      for (final product in page.products) {
        if (existingIds.add(product.id)) {
          merged.add(product);
        }
      }

      _items = merged;
      _nextPage = page.nextPage;
      _isLoadingMore = false;
      _loadMoreError = null;
      _safeNotify();
    } on CatalogApiException catch (e) {
      if (_disposed || gen != _generation) return;
      _isLoadingMore = false;
      _loadMoreError = e.message;
      _safeNotify();
    } catch (_) {
      if (_disposed || gen != _generation) return;
      _isLoadingMore = false;
      _loadMoreError = 'Gagal memuat halaman berikutnya.';
      _safeNotify();
    }
  }

  /// Refreshes live catalog data from the network without falling back to cache.
  Future<void> refresh() async {
    _api.clearSearchCache();
    await loadInitial(allowCacheFallback: false);
  }

  /// Handles search input changes with a 400ms debounce and generation guard.
  void onSearchChanged(String query) {
    final trimmed = query.trim();
    _searchQuery = trimmed;
    _searchDebounce?.cancel();

    if (trimmed.isEmpty) {
      loadInitial();
      return;
    }

    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (_disposed) return;
      final gen = ++_generation;
      _status = CatalogStatus.loading;
      _isOfflineCache = false;
      _offlineNotice = null;
      _errorMessage = null;
      _canRetry = false;
      _isLoadingMore = false;
      _loadMoreError = null;
      _nextPage = null;
      _safeNotify();
      _fetchSearchWithGeneration(gen, trimmed);
    });
  }

  /// Selects or clears the active category filter and reloads items.
  Future<void> selectCategory(String? key) async {
    final normalized = (key == null || key.trim().isEmpty) ? null : key.trim();
    if (_selectedCategoryKey == normalized && _status != CatalogStatus.error) {
      return;
    }

    _selectedCategoryKey = normalized;
    await loadInitial();
  }
}
