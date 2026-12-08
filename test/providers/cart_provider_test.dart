import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/providers/cart_provider.dart';

import '../fakes/fakes.dart';

StoreProduct _makeProduct({
  int? id = 1,
  String ownerUid = 'uid-1',
  String catalogId = 'cat-1',
  String name = 'Kopi Susu',
  int salePrice = 12000,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return StoreProduct(
    id: id,
    ownerUid: ownerUid,
    catalogProductId: catalogId,
    sku: '00101',
    name: name,
    referencePrice: salePrice,
    salePrice: salePrice,
    unitLabel: 'cup',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late FakeLocalDatabaseRepository fakeDb;
  late CartProvider cart;

  setUp(() {
    fakeDb = FakeLocalDatabaseRepository();
    cart = CartProvider(db: fakeDb, ownerUid: 'uid-1');
  });

  tearDown(() {
    cart.dispose();
  });

  test('adding same product twice merges into one CartItem with qty 2', () {
    final kopi = _makeProduct(id: 10, salePrice: 15000);

    cart.addProduct(kopi);
    cart.addProduct(kopi);

    expect(cart.items, hasLength(1));
    expect(cart.items.first.quantity, 2);
    expect(cart.items.first.subtotal, 30000);
    expect(cart.totalItems, 2);
    expect(cart.totalAmount, 30000);
  });

  test('increment, decrement, and removeItem update counts and totals', () {
    final kopi = _makeProduct(id: 10, salePrice: 15000);
    final roti = _makeProduct(
      id: 20,
      catalogId: 'cat-2',
      name: 'Roti Bakar',
      salePrice: 10000,
    );

    cart.addProduct(kopi);
    cart.addProduct(roti);
    cart.increment(10);

    expect(cart.totalItems, 3);
    expect(cart.totalAmount, 40000);

    cart.decrement(10);
    expect(cart.items.firstWhere((i) => i.storeProduct.id == 10).quantity, 1);
    expect(cart.totalItems, 2);
    expect(cart.totalAmount, 25000);

    // Decrementing at quantity 1 removes the item.
    cart.decrement(10);
    expect(cart.items, hasLength(1));
    expect(cart.items.first.storeProduct.id, 20);
    expect(cart.totalItems, 1);
    expect(cart.totalAmount, 10000);

    cart.removeItem(20);
    expect(cart.items, isEmpty);
    expect(cart.totalItems, 0);
    expect(cart.totalAmount, 0);
  });

  test('checkoutCash with insufficient amountPaid throws without DB save', () async {
    final kopi = _makeProduct(id: 1, salePrice: 15000);
    cart.addProduct(kopi);

    await expectLater(
      cart.checkoutCash(10000),
      throwsArgumentError,
    );

    expect(fakeDb.saveCashSaleCalls, 0);
    expect(cart.items, hasLength(1));
    expect(cart.errorMessage, isNotNull);
  });

  test('checkoutCash with empty cart throws StateError without DB save', () async {
    await expectLater(
      cart.checkoutCash(10000),
      throwsStateError,
    );
    expect(fakeDb.saveCashSaleCalls, 0);
  });

  test('checkoutCash with valid amountPaid saves SaleTransaction and clears cart', () async {
    final kopi = _makeProduct(id: 1, salePrice: 12000);
    final roti = _makeProduct(
      id: 2,
      catalogId: 'cat-2',
      name: 'Roti',
      salePrice: 8000,
    );
    cart.addProduct(kopi);
    cart.addProduct(kopi);
    cart.addProduct(roti);

    final tx = await cart.checkoutCash(50000);

    expect(fakeDb.saveCashSaleCalls, 1);
    expect(tx.total, 32000);
    expect(tx.amountPaid, 50000);
    expect(tx.changeAmount, 18000);
    expect(tx.items, hasLength(2));
    expect(cart.items, isEmpty);
    expect(cart.totalItems, 0);
    expect(cart.totalAmount, 0);
    expect(cart.isSaving, false);
    expect(cart.errorMessage, isNull);
  });

  test('checkoutCash preserves cart items when DB save fails', () async {
    final kopi = _makeProduct(id: 1, salePrice: 12000);
    cart.addProduct(kopi);
    cart.addProduct(kopi);
    fakeDb.shouldFailSaveSale = true;

    await expectLater(
      cart.checkoutCash(30000),
      throwsStateError,
    );

    expect(fakeDb.saveCashSaleCalls, 1);
    expect(cart.items, hasLength(1));
    expect(cart.items.first.quantity, 2);
    expect(cart.totalAmount, 24000);
    expect(cart.isSaving, false);
    expect(cart.errorMessage, isNotNull);
  });

  test('syncProduct updates matching cart item price and unit while keeping quantity', () {
    final kopi = _makeProduct(id: 10, name: 'Kopi Susu', salePrice: 12000);
    cart.addProduct(kopi);
    cart.addProduct(kopi);

    var notifications = 0;
    cart.addListener(() => notifications++);

    final updated = kopi.copyWith(
      name: 'Kopi Susu Gula Aren',
      salePrice: 15000,
      unitLabel: 'gelas',
    );
    cart.syncProduct(updated);

    expect(notifications, 1);
    expect(cart.items, hasLength(1));
    expect(cart.items.first.quantity, 2);
    expect(cart.items.first.storeProduct.name, 'Kopi Susu Gula Aren');
    expect(cart.items.first.storeProduct.salePrice, 15000);
    expect(cart.items.first.storeProduct.unitLabel, 'gelas');
    expect(cart.items.first.subtotal, 30000);
    expect(cart.totalAmount, 30000);
  });

  test('syncProduct ignores absent products and unpersisted products without notifying', () {
    final kopi = _makeProduct(id: 10, salePrice: 12000);
    cart.addProduct(kopi);

    var notifications = 0;
    cart.addListener(() => notifications++);

    cart.syncProduct(_makeProduct(id: 99, catalogId: 'cat-99', salePrice: 20000));
    cart.syncProduct(_makeProduct(id: null, catalogId: 'cat-0', salePrice: 20000));

    expect(notifications, 0);
    expect(cart.items, hasLength(1));
    expect(cart.items.first.storeProduct.salePrice, 12000);
  });
}
