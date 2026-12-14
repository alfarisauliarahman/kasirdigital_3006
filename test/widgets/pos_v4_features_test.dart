import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/app.dart';
import 'package:kasirdigital_3006/models/cart_item.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/models/store_product.dart';
import 'package:kasirdigital_3006/models/user_session.dart';
import 'package:kasirdigital_3006/providers/cart_provider.dart';
import 'package:kasirdigital_3006/providers/store_provider.dart';
import 'package:kasirdigital_3006/screens/barcode_scanner_screen.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';
import 'package:kasirdigital_3006/theme/app_theme.dart';
import 'package:provider/provider.dart';

import '../fakes/fakes.dart';

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets(
    'Manual product creation and hold/resume antrean work end-to-end on KasirScreen',
    (tester) async {
      _setViewport(tester, const Size(390, 844));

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

      await tester.tap(find.byKey(const ValueKey('kasir_manual_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('manual_product_name_field')),
        'Es Batu Kristal',
      );
      await tester.enterText(
        find.byKey(const ValueKey('manual_product_price_field')),
        '5000',
      );
      await tester.tap(find.byKey(const ValueKey('manual_product_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('1 barang toko aktif'), findsOneWidget);
      expect(find.text('1 item terpilih'), findsOneWidget);
      expect(find.text('Rp5.000'), findsAtLeastNWidgets(1));

      await tester.tap(find.byKey(const ValueKey('kasir_hold_button')));
      await tester.pumpAndSettle();

      expect(find.text('Rp0'), findsOneWidget);
      expect(find.text('Antrean (1)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('kasir_hold_button')));
      await tester.pumpAndSettle();

      expect(find.text('Transaksi Ditahan (1)'), findsOneWidget);
      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();

      expect(find.text('1 item terpilih'), findsOneWidget);
      expect(find.text('Rp5.000'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'BarcodeScannerScreen matches store SKU into cart and handles unknown SKU via manual input',
    (tester) async {
      _setViewport(tester, const Size(390, 844));

      final db = FakeLocalDatabaseRepository();
      final now = DateTime.now().toUtc();
      await db.saveStoreProduct(
        StoreProduct(
          ownerUid: 'u1',
          catalogProductId: 'cat-1',
          sku: '8460479',
          name: '100 Plus Original Can',
          salePrice: 7500,
          unitLabel: 'pcs',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final storeProvider = StoreProvider(db: db, ownerUid: 'u1');
      await storeProvider.load();
      final cartProvider = CartProvider(db: db, ownerUid: 'u1');
      addTearDown(storeProvider.dispose);
      addTearDown(cartProvider.dispose);

      void Function(String code)? triggerDetect;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<StoreProvider>.value(value: storeProvider),
            ChangeNotifierProvider<CartProvider>.value(value: cartProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: BarcodeScannerScreen(
              cameraBuilder: (context, onDetect) {
                triggerDetect = onDetect;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(triggerDetect, isNotNull);
      triggerDetect!('8460479');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('scanner_matched_banner')),
        findsOneWidget,
      );
      expect(cartProvider.totalItems, 1);
      expect(cartProvider.totalAmount, 7500);

      await tester.tap(find.byKey(const ValueKey('scanner_manual_sku_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('scanner_manual_sku_field')),
        '999888777',
      );
      await tester.tap(find.byKey(const ValueKey('scanner_manual_sku_submit')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('scanner_missing_banner')),
        findsOneWidget,
      );
      expect(find.text('Barcode 999888777 belum ada di toko'), findsOneWidget);
    },
  );

  testWidgets(
    'Checkout POS numpad, QRIS payment mode, and Salin Struk receipt copy work cleanly',
    (tester) async {
      _setViewport(tester, const Size(412, 920));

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
          sku: '899001',
          name: 'Indomie Goreng Spesial',
          salePrice: 3500,
          unitLabel: 'pcs',
          createdAt: now,
          updatedAt: now,
        ),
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

      await tester.tap(find.byKey(ValueKey('add_to_cart_${p1.id}')));
      await tester.pump();
      await tester.tap(find.byKey(ValueKey('add_to_cart_${p1.id}')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Bayar'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const ValueKey('numpad_5')));
      await tester.tap(find.byKey(const ValueKey('numpad_1')));
      await tester.tap(find.byKey(const ValueKey('numpad_0')));
      await tester.tap(find.byKey(const ValueKey('numpad_000')));
      await tester.pumpAndSettle();

      expect(find.text('Rp3.000'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const ValueKey('checkout_method_qris')),
      );
      await tester.tap(find.byKey(const ValueKey('checkout_method_qris')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('checkout_qris_card')),
        findsOneWidget,
      );
      expect(find.text('QRIS DINAMIS TOKO'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('checkout_submit_button')));
      await tester.pumpAndSettle();

      String? copiedText;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );

      expect(find.text('Struk Transaksi'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('receipt_copy_button')));
      await tester.pumpAndSettle();

      expect(copiedText, contains('KD3006-00001'));
      expect(copiedText, contains('Indomie Goreng Spesial'));
      expect(
        find.text('Struk KD3006-00001 disalin ke clipboard.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Tablet >= 840dp renders Topbar, Split Register, and Split History Preview',
    (tester) async {
      _setViewport(tester, const Size(1024, 768));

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
          sku: '112201',
          name: '100 Plus Original Can',
          salePrice: 7500,
          unitLabel: 'pcs',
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

      expect(find.byKey(const ValueKey('tablet_pos_topbar')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('kasir_tablet_split_layout')),
        findsOneWidget,
      );

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('history_tablet_split_layout')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('history_tablet_detail_pane')),
        findsOneWidget,
      );
      expect(find.text('Detail KD3006-00001'), findsOneWidget);
    },
  );

  testWidgets(
    'Searching Kasir finds products from online CatalogApi and + Jual adds to store and cart',
    (tester) async {
      _setViewport(tester, const Size(390, 844));

      final auth = FakeAuthService(
        initialSession: const UserSession(uid: 'u1', email: 'kasir@toko.id'),
      );
      addTearDown(auth.dispose);

      final api = FakeCatalogApi(
        searchCatalog: const [
          CatalogProduct(
            id: 'cat-indomie',
            sku: '899001',
            name: 'Indomie Goreng Spesial 85Gr',
            price: 3500,
            currency: 'IDR',
          ),
        ],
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

      await tester.enterText(
        find.byType(TextField).first,
        'indomie',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Dari Katalog Online (1)'), findsOneWidget);
      expect(find.text('Indomie Goreng Spesial 85Gr'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('kasir_catalog_quick_add_cat-indomie')),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 barang toko aktif'), findsOneWidget);
      expect(find.text('1 item terpilih'), findsOneWidget);
      expect(find.text('Rp3.500'), findsAtLeastNWidgets(1));
    },
  );

  testWidgets(
    'BarcodeScannerScreen auto-imports online priced product and renders pending price banner when price is 0',
    (tester) async {
      _setViewport(tester, const Size(390, 844));

      final db = FakeLocalDatabaseRepository();
      final storeProvider = StoreProvider(db: db, ownerUid: 'u1');
      await storeProvider.load();
      final cartProvider = CartProvider(db: db, ownerUid: 'u1');
      final api = FakeCatalogApi(
        searchCatalog: const [
          CatalogProduct(
            id: 'aeon-aqua-600',
            sku: '8886008101053',
            name: 'Aqua Botle 600Ml',
            price: 3200,
            currency: 'IDR',
          ),
          CatalogProduct(
            id: 'off-zero-price',
            sku: '0089686010824',
            name: 'Indomie Mi Goreng',
            price: 0,
            currency: 'IDR',
          ),
        ],
      );
      addTearDown(storeProvider.dispose);
      addTearDown(cartProvider.dispose);

      void Function(String code)? triggerDetect;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<StoreProvider>.value(value: storeProvider),
            ChangeNotifierProvider<CartProvider>.value(value: cartProvider),
            Provider<CatalogApi>.value(value: api),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            home: BarcodeScannerScreen(
              cameraBuilder: (context, onDetect) {
                triggerDetect = onDetect;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(triggerDetect, isNotNull);
      triggerDetect!('8886008101053');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('scanner_matched_banner')),
        findsOneWidget,
      );
      expect(find.text('Aqua Botle 600Ml'), findsAtLeastNWidgets(1));
      expect(storeProvider.items.length, 1);
      expect(cartProvider.totalItems, 1);
      expect(cartProvider.totalAmount, 3200);

      triggerDetect!('089686010824');
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('scanner_online_found_banner')),
        findsOneWidget,
      );
      expect(find.text('Indomie Mi Goreng'), findsOneWidget);
      expect(find.text('Atur Harga'), findsOneWidget);
    },
  );
}
