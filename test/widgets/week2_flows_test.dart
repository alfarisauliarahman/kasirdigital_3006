import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/app.dart';
import 'package:kasirdigital_3006/models/cart_item.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/models/user_session.dart';
import 'package:kasirdigital_3006/services/auth_service.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';

import '../fakes/fakes.dart';

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('Register validates fields, surfaces auth failures, and enters MainShell', (
    tester,
  ) async {
    _setViewport(tester, const Size(390, 844));

    final auth = FakeAuthService();
    addTearDown(auth.dispose);
    final api = FakeCatalogApi(
      pages: {
        1: const CatalogPage(
          page: 1,
          limit: 20,
          total: 0,
          totalPages: 0,
          products: [],
        ),
      },
    );
    final db = FakeLocalDatabaseRepository();
    final prefs = FakePreferencesStore();

    await tester.pumpWidget(
      KasirDigitalApp(
        authService: auth,
        catalogApi: api,
        database: db,
        preferencesStore: prefs,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('login_open_register_button')));
    await tester.pumpAndSettle();

    expect(find.text('Daftar Akun Toko'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('register_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Masukkan alamat email yang valid.'), findsOneWidget);
    expect(find.text('Kata sandi minimal 6 karakter.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('register_email_field')),
      'baru@toko.id',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register_password_field')),
      'rahasia1',
    );
    await tester.enterText(
      find.byKey(const ValueKey('register_confirm_field')),
      'berbeda2',
    );
    await tester.tap(find.byKey(const ValueKey('register_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Konfirmasi kata sandi tidak sama.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('register_confirm_field')),
      'rahasia1',
    );
    auth.registerError = const AuthFailure('Email ini sudah terdaftar.');
    await tester.tap(find.byKey(const ValueKey('register_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('Email ini sudah terdaftar.'), findsOneWidget);

    auth.registerError = null;
    await tester.tap(find.byKey(const ValueKey('register_submit_button')));
    await tester.pumpAndSettle();

    expect(find.text('0 barang toko aktif'), findsOneWidget);
    expect(auth.registerCalls, 2);
  });

  testWidgets('Editing store product price syncs active cart dock and checkout total', (
    tester,
  ) async {
    _setViewport(tester, const Size(390, 844));

    final auth = FakeAuthService(
      initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
    );
    addTearDown(auth.dispose);

    final db = FakeLocalDatabaseRepository();
    final now = DateTime.now().toUtc();
    final product = await db.saveStoreProduct(
      StoreProduct(
        ownerUid: 'u1',
        catalogProductId: 'cat-1',
        sku: '00123',
        name: 'Kopi Susu 250Ml',
        salePrice: 10000,
        unitLabel: 'pcs',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final api = FakeCatalogApi(
      pages: {
        1: const CatalogPage(
          page: 1,
          limit: 20,
          total: 0,
          totalPages: 0,
          products: [],
        ),
      },
    );
    final prefs = FakePreferencesStore();

    await tester.pumpWidget(
      KasirDigitalApp(
        authService: auth,
        catalogApi: api,
        database: db,
        preferencesStore: prefs,
      ),
    );
    await tester.pumpAndSettle();

    final addButton = find.byKey(ValueKey('add_to_cart_${product.id}'));
    await tester.tap(addButton);
    await tester.pump();
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    expect(find.text('2 item terpilih'), findsOneWidget);
    expect(find.text('Rp20.000'), findsOneWidget);

    await tester.tap(find.text('Kopi Susu 250Ml'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('product_action_edit')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('edit_price_field')),
      '12500',
    );
    await tester.tap(find.byKey(const ValueKey('edit_save_button')));
    await tester.pumpAndSettle();

    expect(find.text('Rp12.500'), findsOneWidget);
    expect(find.text('Rp25.000'), findsOneWidget);

    await tester.tap(find.text('Bayar'));
    await tester.pumpAndSettle();

    expect(find.text('Total Belanja (2 item)'), findsOneWidget);
    expect(find.text('Rp25.000'), findsAtLeastNWidgets(1));
  });

  testWidgets('Catalog serves cached SQLite data offline and transitions to error on retry', (
    tester,
  ) async {
    _setViewport(tester, const Size(390, 844));

    final auth = FakeAuthService(
      initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
    );
    addTearDown(auth.dispose);

    final db = FakeLocalDatabaseRepository();
    await db.saveCatalogPageCache(
      const CatalogPage(
        page: 1,
        limit: 20,
        total: 1,
        totalPages: 1,
        products: [
          CatalogProduct(
            id: 'cached-beras',
            sku: '00555',
            name: 'Beras Pulen Cached 5Kg',
            price: 68000,
            currency: 'IDR',
          ),
        ],
      ),
    );

    final api = FakeCatalogApi()
      ..fetchPageError = const CatalogApiException(
        kind: CatalogErrorKind.network,
        message: 'Koneksi internet terputus.',
        retryable: true,
      );
    final prefs = FakePreferencesStore();

    await tester.pumpWidget(
      KasirDigitalApp(
        authService: auth,
        catalogApi: api,
        database: db,
        preferencesStore: prefs,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Katalog'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('catalog_offline_banner')),
      findsOneWidget,
    );
    expect(find.text('Mode offline (data SQLite terakhir)'), findsOneWidget);
    expect(find.text('Beras Pulen Cached 5Kg'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('catalog_offline_retry_button')));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat katalog'), findsOneWidget);
    expect(find.text('Coba Lagi'), findsOneWidget);
  });

  testWidgets('History displays sales summary metrics and returns via Hari Ini shortcut', (
    tester,
  ) async {
    _setViewport(tester, const Size(390, 844));

    final auth = FakeAuthService(
      initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
    );
    addTearDown(auth.dispose);

    final db = FakeLocalDatabaseRepository();
    final now = DateTime.now();
    final prod = await db.saveStoreProduct(
      StoreProduct(
        ownerUid: 'u1',
        catalogProductId: 'cat-1',
        sku: '00101',
        name: 'Susu Kotak UHT',
        salePrice: 10000,
        unitLabel: 'kotak',
        createdAt: now.toUtc(),
        updatedAt: now.toUtc(),
      ),
    );
    await db.saveCashSale(
      ownerUid: 'u1',
      items: [CartItem(storeProduct: prod, quantity: 2)],
      amountPaid: 20000,
      now: DateTime(now.year, now.month, now.day, 10),
    );
    await db.saveCashSale(
      ownerUid: 'u1',
      items: [CartItem(storeProduct: prod, quantity: 1)],
      amountPaid: 10000,
      now: DateTime(now.year, now.month, now.day, 12),
    );

    final api = FakeCatalogApi();
    final prefs = FakePreferencesStore();

    await tester.pumpWidget(
      KasirDigitalApp(
        authService: auth,
        catalogApi: api,
        database: db,
        preferencesStore: prefs,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();

    expect(find.text('Rp30.000'), findsOneWidget);
    expect(find.text('2 transaksi selesai'), findsOneWidget);
    expect(find.text('3 item'), findsOneWidget);
    expect(find.text('Rp15.000'), findsOneWidget);
    expect(find.byKey(const ValueKey('history_today_button')), findsNothing);

    await tester.tap(find.byTooltip('Hari sebelumnya'));
    await tester.pumpAndSettle();

    expect(find.text('Belum ada transaksi'), findsOneWidget);
    expect(find.byKey(const ValueKey('history_today_button')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('history_today_button')));
    await tester.pumpAndSettle();

    expect(find.text('2 transaksi selesai'), findsOneWidget);
    expect(find.byKey(const ValueKey('history_today_button')), findsNothing);
  });

  testWidgets('Responsive LayoutBuilder adapts Kasir, Checkout, and Katalog on 1024x768', (
    tester,
  ) async {
    _setViewport(tester, const Size(1024, 768));

    final auth = FakeAuthService(
      initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
    );
    addTearDown(auth.dispose);

    final db = FakeLocalDatabaseRepository();
    final now = DateTime.now().toUtc();
    final p1 = await db.saveStoreProduct(
      StoreProduct(
        ownerUid: 'u1',
        catalogProductId: 'cat-1',
        sku: '00101',
        name: 'Minyak Goreng Kelapa Sawit Kemasan Isi Ulang 2 Liter',
        salePrice: 34000,
        unitLabel: 'pouch',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await db.saveStoreProduct(
      StoreProduct(
        ownerUid: 'u1',
        catalogProductId: 'cat-2',
        sku: '00102',
        name: 'Gula Pasir Kristal Putih 1Kg',
        salePrice: 17500,
        unitLabel: 'kg',
        createdAt: now,
        updatedAt: now,
      ),
    );

    final api = FakeCatalogApi(
      pages: {
        1: const CatalogPage(
          page: 1,
          limit: 20,
          total: 4,
          totalPages: 1,
          products: [
            CatalogProduct(
              id: 'p1',
              sku: '001',
              name: 'Produk Katalog 1',
              price: 5000,
              currency: 'IDR',
            ),
            CatalogProduct(
              id: 'p2',
              sku: '002',
              name: 'Produk Katalog 2',
              price: 6000,
              currency: 'IDR',
            ),
            CatalogProduct(
              id: 'p3',
              sku: '003',
              name: 'Produk Katalog 3',
              price: 7000,
              currency: 'IDR',
            ),
            CatalogProduct(
              id: 'p4',
              sku: '004',
              name: 'Produk Katalog 4',
              price: 8000,
              currency: 'IDR',
            ),
          ],
        ),
      },
    );
    final prefs = FakePreferencesStore();

    await tester.pumpWidget(
      KasirDigitalApp(
        authService: auth,
        catalogApi: api,
        database: db,
        preferencesStore: prefs,
      ),
    );
    await tester.pumpAndSettle();

    final kasirGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    final kasirDelegate =
        kasirGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(kasirDelegate.crossAxisCount, 3);

    await tester.tap(find.byKey(ValueKey('add_to_cart_${p1.id}')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bayar'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('checkout_wide_layout')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('checkout_cash_field')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('checkout_submit_button')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Katalog'));
    await tester.pumpAndSettle();

    final catalogGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    final catalogDelegate =
        catalogGrid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(catalogDelegate.crossAxisCount, 4);
  });
}
