import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/cart_item.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

StoreProduct _buildStoreProduct({
  required String ownerUid,
  String catalogId = 'cat-1',
  String sku = '00123',
  String name = 'Teh Botol',
  int salePrice = 5000,
  String unitLabel = 'botol',
}) {
  final now = DateTime.utc(2026, 5, 1);
  return StoreProduct(
    ownerUid: ownerUid,
    catalogProductId: catalogId,
    sku: sku,
    name: name,
    referencePrice: salePrice,
    salePrice: salePrice,
    unitLabel: unitLabel,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  late SqfliteDatabaseService db;

  setUp(() {
    db = SqfliteDatabaseService(
      databaseFactory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('enforces strict UID isolation for store products and receipts', () async {
    final prodA = await db.saveStoreProduct(
      _buildStoreProduct(ownerUid: 'uid-A', catalogId: 'cat-1', name: 'Produk A'),
    );
    final prodB = await db.saveStoreProduct(
      _buildStoreProduct(ownerUid: 'uid-B', catalogId: 'cat-1', name: 'Produk B'),
    );

    final listA = await db.listStoreProducts('uid-A');
    final listB = await db.listStoreProducts('uid-B');

    expect(listA.map((p) => p.name), ['Produk A']);
    expect(listB.map((p) => p.name), ['Produk B']);
    expect(await db.findStoreProductByCatalogId('uid-A', 'cat-1'), isNotNull);
    expect(
      (await db.findStoreProductByCatalogId('uid-B', 'cat-1'))?.name,
      'Produk B',
    );

    // Deleting A's product id with uid-B does not remove A's product.
    await db.deleteStoreProduct('uid-B', prodA.id!);
    expect(await db.listStoreProducts('uid-A'), hasLength(1));

    final saleDate = DateTime(2026, 6, 10, 14, 0);
    final saleA = await db.saveCashSale(
      ownerUid: 'uid-A',
      items: [CartItem(storeProduct: prodA, quantity: 2)],
      amountPaid: 15000,
      now: saleDate,
    );
    await db.saveCashSale(
      ownerUid: 'uid-B',
      items: [CartItem(storeProduct: prodB, quantity: 1)],
      amountPaid: 5000,
      now: saleDate,
    );

    expect(await db.getReceipt('uid-A', saleA.id), isNotNull);
    expect(await db.getReceipt('uid-B', saleA.id), isNull);

    final salesA = await db.listSalesByDate('uid-A', saleDate);
    final salesB = await db.listSalesByDate('uid-B', saleDate);
    expect(salesA, hasLength(1));
    expect(salesA.first.items.first.nameSnapshot, 'Produk A');
    expect(salesB, hasLength(1));
    expect(salesB.first.items.first.nameSnapshot, 'Produk B');
  });

  test('preserves immutable sale snapshots after product update and deletion', () async {
    final saved = await db.saveStoreProduct(
      _buildStoreProduct(
        ownerUid: 'uid-A',
        catalogId: 'cat-99',
        sku: '00999',
        name: 'Minyak Goreng 1L',
        salePrice: 18000,
        unitLabel: 'pouch',
      ),
    );

    final sale = await db.saveCashSale(
      ownerUid: 'uid-A',
      items: [CartItem(storeProduct: saved, quantity: 3)],
      amountPaid: 60000,
      now: DateTime(2026, 6, 15, 10, 30),
    );

    // Update the store product's name, price, and unit.
    await db.saveStoreProduct(
      saved.copyWith(
        name: 'Minyak Goreng Premium 2L',
        salePrice: 36000,
        unitLabel: 'jerigen',
      ),
    );

    final receiptAfterUpdate = await db.getReceipt('uid-A', sale.id);
    expect(receiptAfterUpdate, isNotNull);
    expect(receiptAfterUpdate!.items, hasLength(1));
    expect(receiptAfterUpdate.items.first.nameSnapshot, 'Minyak Goreng 1L');
    expect(receiptAfterUpdate.items.first.unitPrice, 18000);
    expect(receiptAfterUpdate.items.first.unitLabelSnapshot, 'pouch');
    expect(receiptAfterUpdate.items.first.subtotal, 54000);

    // Delete the store product completely.
    await db.deleteStoreProduct('uid-A', saved.id!);
    expect(await db.listStoreProducts('uid-A'), isEmpty);

    final receiptAfterDelete = await db.getReceipt('uid-A', sale.id);
    expect(receiptAfterDelete, isNotNull);
    expect(receiptAfterDelete!.items, hasLength(1));
    expect(receiptAfterDelete.items.first.storeProductId, isNull);
    expect(receiptAfterDelete.items.first.nameSnapshot, 'Minyak Goreng 1L');
    expect(receiptAfterDelete.items.first.unitPrice, 18000);
    expect(receiptAfterDelete.items.first.quantity, 3);
    expect(receiptAfterDelete.items.first.subtotal, 54000);
  });

  test('listSalesByDate respects local calendar day boundaries', () async {
    final prod = await db.saveStoreProduct(
      _buildStoreProduct(ownerUid: 'uid-A', salePrice: 5000),
    );

    final beforeMidnight = DateTime(2026, 7, 1, 23, 59, 59, 999);
    final atMidnight = DateTime(2026, 7, 2, 0, 0, 0);
    final endOfDay = DateTime(2026, 7, 2, 23, 59, 59);
    final nextMidnight = DateTime(2026, 7, 3, 0, 0, 0);

    final txJuly1 = await db.saveCashSale(
      ownerUid: 'uid-A',
      items: [CartItem(storeProduct: prod, quantity: 1)],
      amountPaid: 5000,
      now: beforeMidnight,
    );
    final txJuly2Start = await db.saveCashSale(
      ownerUid: 'uid-A',
      items: [CartItem(storeProduct: prod, quantity: 2)],
      amountPaid: 10000,
      now: atMidnight,
    );
    final txJuly2End = await db.saveCashSale(
      ownerUid: 'uid-A',
      items: [CartItem(storeProduct: prod, quantity: 3)],
      amountPaid: 15000,
      now: endOfDay,
    );
    final txJuly3 = await db.saveCashSale(
      ownerUid: 'uid-A',
      items: [CartItem(storeProduct: prod, quantity: 4)],
      amountPaid: 20000,
      now: nextMidnight,
    );

    final july1Sales = await db.listSalesByDate('uid-A', DateTime(2026, 7, 1));
    final july2Sales = await db.listSalesByDate('uid-A', DateTime(2026, 7, 2));
    final july3Sales = await db.listSalesByDate('uid-A', DateTime(2026, 7, 3));

    expect(july1Sales.map((s) => s.id), [txJuly1.id]);
    expect(july2Sales.map((s) => s.id), [txJuly2End.id, txJuly2Start.id]);
    expect(july3Sales.map((s) => s.id), [txJuly3.id]);
  });

  test('saves and loads cached catalog page and categories round-trip', () async {
    expect(await db.loadCatalogPageCache(1), isNull);
    expect(await db.loadCatalogCategoriesCache(), isEmpty);

    const page = CatalogPage(
      page: 1,
      limit: 20,
      total: 1,
      totalPages: 1,
      nextPage: null,
      products: [
        CatalogProduct(
          id: 'cat-1',
          sku: '00123',
          name: 'Teh Botol Sosro 450Ml',
          price: 5500,
          originalPrice: 6000,
          currency: 'IDR',
          categoryKey: 'minuman',
          category: 'Minuman',
          quantityText: ['450 ml'],
          imageUrl: 'https://example.com/teh.jpg',
        ),
      ],
    );
    const categories = [
      CatalogCategory(key: 'minuman', name: 'Minuman', productCount: 120),
      CatalogCategory(key: 'makanan', name: 'Makanan', productCount: 340),
    ];

    await db.saveCatalogPageCache(page);
    await db.saveCatalogCategoriesCache(categories);

    final loadedPage = await db.loadCatalogPageCache(1);
    expect(loadedPage, isNotNull);
    expect(loadedPage!.page, 1);
    expect(loadedPage.products, hasLength(1));
    expect(loadedPage.products.first.id, 'cat-1');
    expect(loadedPage.products.first.sku, '00123');
    expect(loadedPage.products.first.originalPrice, 6000);
    expect(loadedPage.products.first.quantityText, ['450 ml']);

    final loadedCategories = await db.loadCatalogCategoriesCache();
    expect(loadedCategories, hasLength(2));
    expect(loadedCategories.first.key, 'minuman');
    expect(loadedCategories.last.productCount, 340);
  });

  test('upgrades v1 SQLite database to v2 while preserving store data', () async {
    final tempDir = Directory.systemTemp.createTempSync('kasirdigital_v1_');
    addTearDown(() => tempDir.deleteSync(recursive: true));
    final dbPath = p.join(tempDir.path, 'legacy_v1.db');

    final legacyDb = await databaseFactoryFfi.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (dbConn, _) async {
          await dbConn.execute('''
            CREATE TABLE store_products (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              owner_uid TEXT NOT NULL,
              catalog_product_id TEXT NOT NULL,
              sku TEXT NOT NULL DEFAULT '',
              name TEXT NOT NULL,
              reference_price INTEGER,
              sale_price INTEGER NOT NULL,
              unit_label TEXT NOT NULL DEFAULT 'pcs',
              quantity_label TEXT,
              image_url TEXT,
              category_key TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              UNIQUE(owner_uid, catalog_product_id)
            )
          ''');
          await dbConn.execute('''
            CREATE TABLE sale_transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              owner_uid TEXT NOT NULL,
              created_at TEXT NOT NULL,
              total INTEGER NOT NULL,
              amount_paid INTEGER NOT NULL,
              change_amount INTEGER NOT NULL
            )
          ''');
          await dbConn.execute('''
            CREATE TABLE sale_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              transaction_id INTEGER NOT NULL,
              store_product_id INTEGER,
              catalog_product_id TEXT,
              name_snapshot TEXT NOT NULL,
              sku_snapshot TEXT,
              unit_label_snapshot TEXT NOT NULL,
              unit_price INTEGER NOT NULL,
              quantity INTEGER NOT NULL,
              subtotal INTEGER NOT NULL
            )
          ''');
        },
      ),
    );
    await legacyDb.insert('store_products', {
      'owner_uid': 'uid-legacy',
      'catalog_product_id': 'cat-legacy',
      'sku': '00777',
      'name': 'Produk V1',
      'reference_price': 4500,
      'sale_price': 5000,
      'unit_label': 'pcs',
      'created_at': DateTime.utc(2026, 5, 1).toIso8601String(),
      'updated_at': DateTime.utc(2026, 5, 1).toIso8601String(),
    });
    await legacyDb.close();

    final upgradedService = SqfliteDatabaseService(
      databaseFactory: databaseFactoryFfi,
      databasePath: dbPath,
    );
    addTearDown(upgradedService.close);

    final preserved = await upgradedService.listStoreProducts('uid-legacy');
    expect(preserved, hasLength(1));
    expect(preserved.first.name, 'Produk V1');
    expect(preserved.first.sku, '00777');

    await upgradedService.saveCatalogPageCache(
      const CatalogPage(
        page: 1,
        limit: 20,
        total: 1,
        totalPages: 1,
        products: [
          CatalogProduct(
            id: 'cached-v2',
            sku: '00888',
            name: 'Produk Cache V2',
            price: 9000,
            currency: 'IDR',
          ),
        ],
      ),
    );
    final loadedCache = await upgradedService.loadCatalogPageCache(1);
    expect(loadedCache?.products.first.name, 'Produk Cache V2');
  });
}
