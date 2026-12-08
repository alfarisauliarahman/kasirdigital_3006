import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/cart_item.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/providers/history_provider.dart';

import '../fakes/fakes.dart';

Future<StoreProduct> _seedStoreProduct(FakeLocalDatabaseRepository db) {
  final now = DateTime.now().toUtc();
  return db.saveStoreProduct(
    StoreProduct(
      ownerUid: 'uid-hist',
      catalogProductId: 'cat-1',
      sku: '00101',
      name: 'Roti Tawar',
      salePrice: 10000,
      unitLabel: 'bks',
      createdAt: now,
      updatedAt: now,
    ),
  );
}

void main() {
  late FakeLocalDatabaseRepository db;
  late HistoryProvider history;

  setUp(() {
    db = FakeLocalDatabaseRepository();
    history = HistoryProvider(db: db, ownerUid: 'uid-hist');
  });

  tearDown(() {
    history.dispose();
  });

  test('loadForDate computes revenue, totalItemsSold, average, and isSelectedToday', () async {
    final prod = await _seedStoreProduct(db);
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1, 14);

    final tx1 = await db.saveCashSale(
      ownerUid: 'uid-hist',
      items: [CartItem(storeProduct: prod, quantity: 2)],
      amountPaid: 20000,
      now: DateTime(today.year, today.month, today.day, 9),
    );
    await db.saveCashSale(
      ownerUid: 'uid-hist',
      items: [CartItem(storeProduct: prod, quantity: 1)],
      amountPaid: 10000,
      now: DateTime(today.year, today.month, today.day, 11),
    );
    await db.saveCashSale(
      ownerUid: 'uid-hist',
      items: [CartItem(storeProduct: prod, quantity: 5)],
      amountPaid: 50000,
      now: yesterday,
    );

    await history.loadForDate(today);
    expect(history.isSelectedToday, isTrue);
    expect(history.sales, hasLength(2));
    expect(history.dailyRevenue, 30000);
    expect(history.totalItemsSold, 3);
    expect(history.averageTransactionAmount, 15000);

    final twoDaysAgo = DateTime(today.year, today.month, today.day - 2);
    await history.loadForDate(twoDaysAgo);
    expect(history.isSelectedToday, isFalse);
    expect(history.sales, isEmpty);
    expect(history.dailyRevenue, 0);
    expect(history.totalItemsSold, 0);
    expect(history.averageTransactionAmount, 0);

    final loadedReceipt = await history.loadReceipt(tx1.id);
    expect(loadedReceipt?.id, tx1.id);
    expect(await history.loadReceipt(999), isNull);
  });
}
