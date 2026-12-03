import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/app.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/models/user_session.dart';
import 'package:kasirdigital_3006/services/auth_service.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';

import '../fakes/fakes.dart';

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets(
    'AuthGate shows login errors, enters 4-tab shell, and returns to login on logout',
    (tester) async {
      _setPhoneViewport(tester);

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

      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Daftar Akun Baru'), findsOneWidget);

      auth.signInError = const AuthFailure('Email atau kata sandi tidak cocok.');
      await tester.enterText(
        find.byKey(const ValueKey('login_email_field')),
        'kasir@toko.id',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login_password_field')),
        'salah123',
      );
      await tester.tap(find.byKey(const ValueKey('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Email atau kata sandi tidak cocok.'), findsOneWidget);

      auth.signInError = null;
      await tester.tap(find.byKey(const ValueKey('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('0 barang toko aktif'), findsOneWidget);
      expect(find.text('Kasir'), findsOneWidget);
      expect(find.text('Katalog'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('kasir@toko.id'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('settings_logout_button')));
      await tester.pumpAndSettle();
      expect(find.text('Keluar dari akun ini?'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('settings_confirm_logout_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
      expect(auth.signOutCalls, 1);
    },
  );

  testWidgets(
    'Catalog covers loading, error retry, empty state, and saving item to store',
    (tester) async {
      _setPhoneViewport(tester);

      final auth = FakeAuthService(
        initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
      );
      addTearDown(auth.dispose);

      var attempt = 0;
      Completer<CatalogPage>? loadingCompleter;
      const sampleProduct = CatalogProduct(
        id: 'p-8460479',
        sku: '8460479',
        name: '100 Plus Original Isotonic Drink Can 325Ml',
        price: 6800,
        currency: 'IDR',
        categoryKey: 'minuman',
        category: 'Minuman',
      );

      final api = FakeCatalogApi(
        onFetchPage: (page, _) {
          attempt++;
          if (attempt == 1) {
            loadingCompleter = Completer<CatalogPage>();
            return loadingCompleter!.future;
          }
          if (attempt == 2) {
            return Future.value(
              const CatalogPage(
                page: 1,
                limit: 20,
                total: 0,
                totalPages: 0,
                products: [],
              ),
            );
          }
          return Future.value(
            const CatalogPage(
              page: 1,
              limit: 20,
              total: 1,
              totalPages: 1,
              products: [sampleProduct],
            ),
          );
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
      await tester.pump();
      await tester.pump();

      await tester.tap(find.text('Katalog'));
      await tester.pump();

      expect(find.text('Memuat katalog produk...'), findsOneWidget);

      loadingCompleter!.completeError(
        const CatalogApiException(
          kind: CatalogErrorKind.network,
          message: 'Koneksi internet terputus.',
          retryable: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gagal memuat katalog'), findsOneWidget);
      expect(find.text('Koneksi internet terputus.'), findsOneWidget);

      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      expect(find.text('Produk tidak ditemukan'), findsOneWidget);

      await tester.tap(find.text('Hapus Pencarian'));
      await tester.pumpAndSettle();

      expect(
        find.text('100 Plus Original Isotonic Drink Can 325Ml'),
        findsOneWidget,
      );
      expect(find.text('SKU 8460479'), findsOneWidget);

      await tester.tap(
        find.text('100 Plus Original Isotonic Drink Can 325Ml'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Detail Produk'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('detail_sale_price_field')),
        '7500',
      );
      await tester.tap(find.byKey(const ValueKey('detail_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Di Toko'), findsOneWidget);

      await tester.tap(find.text('Kasir'));
      await tester.pumpAndSettle();

      expect(find.text('1 barang toko aktif'), findsOneWidget);
      expect(find.text('Rp7.500'), findsOneWidget);
    },
  );

  testWidgets(
    'Checkout validates shortage, supports swipe delete, prints receipt, and updates history',
    (tester) async {
      _setPhoneViewport(tester);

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
          sku: '8460479',
          name: 'Minuman Isotonik 325Ml',
          salePrice: 7500,
          unitLabel: 'pcs',
          createdAt: now,
          updatedAt: now,
        ),
      );
      final p2 = await db.saveStoreProduct(
        StoreProduct(
          ownerUid: 'u1',
          catalogProductId: 'cat-2',
          sku: '1006582',
          name: 'Teh Hijau 50Gr',
          salePrice: 22500,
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

      expect(find.text('2 barang toko aktif'), findsOneWidget);

      final addP1 = find.byKey(ValueKey('add_to_cart_${p1.id}'));
      final addP2 = find.byKey(ValueKey('add_to_cart_${p2.id}'));
      await tester.tap(addP1);
      await tester.pump();
      await tester.tap(addP1);
      await tester.pump();
      await tester.tap(addP2);
      await tester.pumpAndSettle();

      expect(find.text('3 item terpilih'), findsOneWidget);
      expect(find.text('Rp37.500'), findsOneWidget);

      await tester.tap(find.text('Bayar'));
      await tester.pumpAndSettle();

      expect(find.text('Pembayaran'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('checkout_cash_field')),
        '20000',
      );
      await tester.pumpAndSettle();

      expect(find.text('Uang Kurang'), findsOneWidget);
      expect(find.text('Kurang Rp17.500'), findsOneWidget);
      final submitDisabled = tester.widget<FilledButton>(
        find.byKey(const ValueKey('checkout_submit_button')),
      );
      expect(submitDisabled.onPressed, isNull);

      await tester.drag(
        find.byKey(ValueKey('cart_item_${p2.id}')),
        const Offset(-450, 0),
      );
      await tester.pumpAndSettle();

      expect(find.text('Total Belanja (2 item)'), findsOneWidget);
      expect(find.text('Rp15.000'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Rp50.000'));
      await tester.pumpAndSettle();

      expect(find.text('Rp35.000'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('checkout_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Struk Transaksi'), findsOneWidget);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expect(find.textContaining('KD3006-00001'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('receipt_done_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      expect(find.text('KD3006-00001'), findsOneWidget);
      expect(find.text('1 transaksi selesai'), findsOneWidget);
    },
  );

  testWidgets('Settings updates store name and switches MaterialApp ThemeMode', (
    tester,
  ) async {
    _setPhoneViewport(tester);

    final auth = FakeAuthService(
      initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
    );
    addTearDown(auth.dispose);

    final api = FakeCatalogApi();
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

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('settings_store_name_field')),
      'Toko Berkah',
    );
    await tester.tap(find.byKey(const ValueKey('settings_save_store_button')));
    await tester.pumpAndSettle();

    expect(prefs.storeName, 'Toko Berkah');

    await tester.tap(find.text('Gelap'));
    await tester.pumpAndSettle();

    expect(prefs.themeMode, ThemeMode.dark);
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
  });
}
