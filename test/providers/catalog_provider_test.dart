import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/providers/catalog_provider.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';

import '../fakes/fakes.dart';

CatalogProduct _product(
  String id, {
  String sku = '00101',
  String name = 'Kopi Susu Kaleng',
  int price = 8500,
  String? categoryKey = 'minuman',
}) {
  return CatalogProduct(
    id: id,
    sku: sku,
    name: name,
    price: price,
    currency: 'IDR',
    categoryKey: categoryKey,
    category: categoryKey == null ? null : 'Minuman',
  );
}

void main() {
  late FakeCatalogApi api;
  late FakeLocalDatabaseRepository db;
  late CatalogProvider provider;

  setUp(() {
    api = FakeCatalogApi();
    db = FakeLocalDatabaseRepository();
    provider = CatalogProvider(api, cacheRepository: db);
  });

  tearDown(() {
    provider.dispose();
  });

  test('loadInitial populates products, categories, hasMore, and saves SQLite cache', () async {
    api.categories = const [
      CatalogCategory(key: 'minuman', name: 'Minuman', productCount: 10),
    ];
    api.pages[1] = CatalogPage(
      page: 1,
      limit: 20,
      total: 40,
      totalPages: 2,
      nextPage: 2,
      products: [_product('p1')],
    );

    await provider.loadInitial();
    await Future<void>.delayed(Duration.zero);

    expect(provider.status, CatalogStatus.data);
    expect(provider.items.map((p) => p.id), ['p1']);
    expect(provider.categories.map((c) => c.key), ['minuman']);
    expect(provider.hasMore, isTrue);
    expect(provider.isOfflineCache, isFalse);
    expect(db.saveCatalogPageCacheCalls, 1);
    expect(db.saveCatalogCategoriesCacheCalls, 1);
  });

  test('loadInitial transitions to empty status when page 1 has no products', () async {
    api.pages[1] = const CatalogPage(
      page: 1,
      limit: 20,
      total: 0,
      totalPages: 0,
      products: [],
    );

    await provider.loadInitial();

    expect(provider.status, CatalogStatus.empty);
    expect(provider.items, isEmpty);
    expect(provider.hasMore, isFalse);
    expect(db.saveCatalogPageCacheCalls, 0);
  });

  test('loadInitial transitions to error with canRetry when offline and no cache exists', () async {
    api.fetchPageError = const CatalogApiException(
      kind: CatalogErrorKind.network,
      message: 'Tidak ada koneksi internet.',
      retryable: true,
    );

    await provider.loadInitial();

    expect(provider.status, CatalogStatus.error);
    expect(provider.errorMessage, 'Tidak ada koneksi internet.');
    expect(provider.canRetry, isTrue);
    expect(provider.isOfflineCache, isFalse);
  });

  test('falls back to SQLite cache when offline and forces error on explicit refresh', () async {
    await db.saveCatalogPageCache(
      CatalogPage(
        page: 1,
        limit: 20,
        total: 2,
        totalPages: 2,
        nextPage: 2,
        products: [_product('cached-1', name: 'Produk Cache')],
      ),
    );
    await db.saveCatalogCategoriesCache(const [
      CatalogCategory(key: 'sembako', name: 'Sembako', productCount: 5),
    ]);

    api.fetchPageError = const CatalogApiException(
      kind: CatalogErrorKind.network,
      message: 'Koneksi internet terputus.',
      retryable: true,
    );
    api.fetchCategoriesError = const CatalogApiException(
      kind: CatalogErrorKind.network,
      message: 'Koneksi internet terputus.',
      retryable: true,
    );

    await provider.loadInitial();
    await Future<void>.delayed(Duration.zero);

    expect(provider.status, CatalogStatus.data);
    expect(provider.isOfflineCache, isTrue);
    expect(provider.offlineNotice, 'Koneksi internet terputus.');
    expect(provider.hasMore, isFalse);
    expect(provider.items.map((p) => p.id), ['cached-1']);
    expect(provider.categories.map((c) => c.key), ['sembako']);

    await provider.refresh();

    expect(provider.status, CatalogStatus.error);
    expect(provider.isOfflineCache, isFalse);
    expect(provider.offlineNotice, isNull);
    expect(provider.errorMessage, 'Koneksi internet terputus.');
    expect(provider.canRetry, isTrue);
  });

  test('loadMore appends deduplicated page 2 and preserves items on error', () async {
    final p1 = _product('p1', name: 'Produk Satu');
    final p2 = _product('p2', name: 'Produk Dua');
    var failPageTwo = true;

    api.onFetchPage = (page, _) async {
      if (page == 1) {
        return CatalogPage(
          page: 1,
          limit: 20,
          total: 2,
          totalPages: 2,
          nextPage: 2,
          products: [p1],
        );
      }
      if (failPageTwo) {
        throw const CatalogApiException(
          kind: CatalogErrorKind.timeout,
          message: 'Permintaan halaman 2 habis waktu.',
          retryable: true,
        );
      }
      return CatalogPage(
        page: 2,
        limit: 20,
        total: 2,
        totalPages: 2,
        nextPage: null,
        products: [p1, p2],
      );
    };

    await provider.loadInitial();
    expect(provider.hasMore, isTrue);

    await provider.loadMore();
    expect(provider.loadMoreError, 'Permintaan halaman 2 habis waktu.');
    expect(provider.isLoadingMore, isFalse);
    expect(provider.items.map((p) => p.id), ['p1']);

    failPageTwo = false;
    await provider.loadMore();
    expect(provider.loadMoreError, isNull);
    expect(provider.items.map((p) => p.id), ['p1', 'p2']);
    expect(provider.hasMore, isFalse);
  });

  test('onSearchChanged debounces rapid input for 400ms', () async {
    api.pages[1] = CatalogPage(
      page: 1,
      limit: 20,
      total: 1,
      totalPages: 1,
      products: [_product('p1', name: 'Beras')],
    );
    api.searchCatalog = [
      _product('p1', name: 'Beras Pandan Wangi'),
      _product('p2', sku: '00999', name: 'Kopi Hitam'),
    ];

    await provider.loadInitial();

    provider.onSearchChanged('ko');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(api.searchCalls, 0);

    provider.onSearchChanged('kopi');
    await Future<void>.delayed(const Duration(milliseconds: 250));
    expect(api.searchCalls, 0);

    await Future<void>.delayed(const Duration(milliseconds: 220));
    expect(api.searchCalls, 1);
    expect(provider.items.map((p) => p.id), ['p2']);
  });

  test('selectCategory filters products and disables infinite scroll pagination', () async {
    api.pages[1] = CatalogPage(
      page: 1,
      limit: 20,
      total: 40,
      totalPages: 2,
      nextPage: 2,
      products: [_product('p1')],
    );
    api.productsByCategory['snack'] = [
      _product('p9', name: 'Keripik Kentang', categoryKey: 'snack'),
    ];

    await provider.loadInitial();
    expect(provider.hasMore, isTrue);

    await provider.selectCategory('snack');
    expect(provider.selectedCategoryKey, 'snack');
    expect(provider.items.map((p) => p.id), ['p9']);
    expect(provider.hasMore, isFalse);

    await provider.selectCategory(null);
    expect(provider.selectedCategoryKey, isNull);
    expect(provider.items.map((p) => p.id), ['p1']);
    expect(provider.hasMore, isTrue);
  });
}
