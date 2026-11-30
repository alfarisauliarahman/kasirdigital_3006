import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/cart_item.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/services/database_service.dart';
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
}
