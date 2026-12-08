import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/providers/store_provider.dart';

import '../fakes/fakes.dart';

CatalogProduct _catalogItem({
  String id = 'cat-1',
  String sku = '00101',
  String name = 'Gula Pasir 1Kg',
  int price = 16000,
}) {
  return CatalogProduct(
    id: id,
    sku: sku,
    name: name,
    price: price,
    currency: 'IDR',
    categoryKey: 'sembako',
    category: 'Sembako',
    quantityText: const ['1 kg'],
  );
}

void main() {
  late FakeLocalDatabaseRepository db;
  late StoreProvider store;

  setUp(() {
    db = FakeLocalDatabaseRepository();
    store = StoreProvider(db: db, ownerUid: 'uid-store');
  });

  tearDown(() {
    store.dispose();
  });

  test('load fetches store products and sets Indonesian error on DB failure', () async {
    db.shouldFailListProducts = true;

    await store.load();
    expect(store.errorMessage, 'Gagal memuat produk toko.');
    expect(store.items, isEmpty);
    expect(store.isLoading, isFalse);

    db.shouldFailListProducts = false;
    await store.load();
    expect(store.errorMessage, isNull);
  });

  test('importOrUpdateProduct validates input and upserts without duplicates', () async {
    final catProduct = _catalogItem();

    await expectLater(
      store.importOrUpdateProduct(
        catalogProduct: catProduct,
        salePrice: 0,
        unitLabel: 'pcs',
      ),
      throwsArgumentError,
    );
    await expectLater(
      store.importOrUpdateProduct(
        catalogProduct: catProduct,
        salePrice: 17500,
        unitLabel: '   ',
      ),
      throwsArgumentError,
    );

    final created = await store.importOrUpdateProduct(
      catalogProduct: catProduct,
      salePrice: 17500,
      unitLabel: 'pak',
    );
    expect(created.id, isNotNull);
    expect(store.items, hasLength(1));
    expect(store.findByCatalogId('cat-1')?.salePrice, 17500);

    final updated = await store.importOrUpdateProduct(
      catalogProduct: catProduct,
      salePrice: 18000,
      unitLabel: 'kg',
    );
    expect(updated.id, created.id);
    expect(store.items, hasLength(1));
    expect(store.items.first.salePrice, 18000);
    expect(store.items.first.unitLabel, 'kg');
  });

  test('updateProduct, deleteProduct, and setSearchQuery keep state consistent', () async {
    final gula = await store.importOrUpdateProduct(
      catalogProduct: _catalogItem(id: 'c1', sku: '00111', name: 'Gula Pasir'),
      salePrice: 17000,
      unitLabel: 'kg',
    );
    final kopi = await store.importOrUpdateProduct(
      catalogProduct: _catalogItem(id: 'c2', sku: '00222', name: 'Kopi Bubuk'),
      salePrice: 12000,
      unitLabel: 'bks',
    );

    final edited = await store.updateProduct(
      gula,
      salePrice: 18500,
      unitLabel: 'pak',
    );
    expect(edited.salePrice, 18500);
    expect(edited.unitLabel, 'pak');
    expect(store.findByCatalogId('c1')?.salePrice, 18500);

    store.setSearchQuery('00222');
    expect(store.filteredItems.map((p) => p.id), [kopi.id]);

    store.setSearchQuery('gula');
    expect(store.filteredItems.map((p) => p.id), [gula.id]);

    await store.deleteProduct(kopi.id!);
    expect(store.items.map((p) => p.id), [gula.id]);
    expect(await db.listStoreProducts('uid-store'), hasLength(1));
  });
}
