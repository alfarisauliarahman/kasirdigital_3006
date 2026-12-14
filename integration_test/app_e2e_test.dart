import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kasirdigital_3006/app.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/models/user_session.dart';
import 'package:kasirdigital_3006/services/auth_service.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';
import 'package:kasirdigital_3006/services/database_service.dart';
import 'package:kasirdigital_3006/services/preferences_service.dart';
import 'package:sqflite/sqflite.dart';

class _E2eAuthService implements AuthService {
  final StreamController<UserSession?> _controller =
      StreamController<UserSession?>.broadcast();
  UserSession? _session;

  @override
  bool get isFirebaseConfigured => true;

  @override
  Stream<UserSession?> authStateChanges() async* {
    yield _session;
    yield* _controller.stream;
  }

  @override
  Future<UserSession> signIn(String email, String password) async {
    final trimmed = email.trim();
    final session = UserSession(uid: 'e2e-$trimmed', email: trimmed);
    _session = session;
    if (!_controller.isClosed) {
      _controller.add(session);
    }
    return session;
  }

  @override
  Future<UserSession> register(String email, String password) {
    return signIn(email, password);
  }

  @override
  Future<void> signOut() async {
    _session = null;
    if (!_controller.isClosed) {
      _controller.add(null);
    }
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}

class _E2eCatalogApi implements CatalogApi {
  static const List<CatalogProduct> _seedProducts = [
    CatalogProduct(
      id: 'e2e-100plus',
      sku: '8460479',
      name: '100 Plus Original Can 325Ml',
      price: 6800,
      currency: 'IDR',
      categoryKey: 'minuman',
      category: 'Minuman',
    ),
    CatalogProduct(
      id: 'e2e-indomie',
      sku: '899001',
      name: 'Indomie Goreng Spesial 85Gr',
      price: 3500,
      currency: 'IDR',
      categoryKey: 'makanan',
      category: 'Makanan',
    ),
  ];

  @override
  Future<CatalogPage> fetchPage(int page) async {
    return const CatalogPage(
      page: 1,
      limit: 20,
      total: 2,
      totalPages: 1,
      nextPage: null,
      products: _seedProducts,
    );
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async {
    return const [
      CatalogCategory(key: 'minuman', name: 'Minuman', productCount: 1),
      CatalogCategory(key: 'makanan', name: 'Makanan', productCount: 1),
    ];
  }

  @override
  Future<List<CatalogProduct>> fetchByCategory(String categoryKey) async {
    return _seedProducts
        .where((item) => item.categoryKey == categoryKey)
        .toList();
  }

  @override
  Future<List<CatalogProduct>> searchProducts(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return const [];
    return _seedProducts
        .where(
          (item) =>
              item.name.toLowerCase().contains(normalized) ||
              item.sku.toLowerCase().contains(normalized),
        )
        .toList();
  }

  @override
  Future<CatalogProduct?> lookupExternalBarcode(String code) async => null;

  @override
  void clearSearchCache() {}
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Full E2E POS flow: login, save catalog item, hold/resume cart, cash checkout, history, logout',
    (tester) async {
      final auth = _E2eAuthService();
      final api = _E2eCatalogApi();
      final db = SqfliteDatabaseService(databasePath: inMemoryDatabasePath);
      final prefs = SharedPreferencesStore();

      await prefs.saveThemeMode(ThemeMode.light);
      await prefs.saveStoreName(SharedPreferencesStore.defaultStoreName);

      addTearDown(() async {
        await auth.dispose();
        await db.close();
      });

      Future<void> clearSnackBars() async {
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
            .clearSnackBars();
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        KasirDigitalApp(
          authService: auth,
          catalogApi: api,
          database: db,
          preferencesStore: prefs,
        ),
      );
      await tester.pumpAndSettle();

      // 1. Login into POS shell
      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('login_email_field')),
        'kasir@toko3006.id',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login_password_field')),
        'Kasir3006!',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('login_submit_button')),
      );
      await tester.tap(find.byKey(const ValueKey('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Kasir'), findsAtLeastNWidgets(1));
      expect(find.text('0 barang toko aktif'), findsOneWidget);

      // 2. Open Katalog tab and save a catalog item into real SQLite store
      await tester.tap(find.text('Katalog').first);
      await tester.pumpAndSettle();

      expect(find.text('100 Plus Original Can 325Ml'), findsOneWidget);
      await tester.tap(find.text('100 Plus Original Can 325Ml'));
      await tester.pumpAndSettle();

      expect(find.text('Detail Produk'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('detail_sale_price_field')),
        '7500',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const ValueKey('detail_save_button')),
      );
      await tester.tap(find.byKey(const ValueKey('detail_save_button')));
      await tester.pumpAndSettle();
      await clearSnackBars();

      expect(find.text('Di Toko'), findsAtLeastNWidgets(1));

      // 3. Return to Kasir tab, add saved item, test Hold & Resume antrean
      await tester.tap(find.text('Kasir').first);
      await tester.pumpAndSettle();

      expect(find.text('1 barang toko aktif'), findsOneWidget);
      final addButtonFinder = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key! as ValueKey<String>).value.startsWith('add_to_cart_'),
      );
      await tester.tap(addButtonFinder.first);
      await tester.pumpAndSettle();

      expect(find.text('1 item terpilih'), findsOneWidget);
      expect(find.text('Rp7.500'), findsAtLeastNWidgets(1));

      await tester.tap(find.byKey(const ValueKey('kasir_hold_button')));
      await tester.pumpAndSettle();
      expect(find.text('Antrean (1)'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('kasir_hold_button')));
      await tester.pumpAndSettle();
      expect(find.text('Transaksi Ditahan (1)'), findsOneWidget);

      await tester.tap(find.text('Lanjutkan'));
      await tester.pumpAndSettle();
      await clearSnackBars();
      expect(find.text('1 item terpilih'), findsOneWidget);

      // 4. Open Checkout, pay cash Rp50.000, verify ReceiptScreen
      final dockBayar = find.descendant(
        of: find.byKey(const ValueKey('floating_cart_dock')),
        matching: find.text('Bayar'),
      );
      await tester.tap(
        dockBayar.evaluate().isNotEmpty
            ? dockBayar
            : find.textContaining('BAYAR').first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Pembayaran'), findsOneWidget);
      await tester.ensureVisible(find.text('Rp50.000'));
      await tester.tap(find.text('Rp50.000'));
      await tester.pumpAndSettle();

      expect(find.text('Rp42.500'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('checkout_submit_button')),
      );
      await tester.tap(find.byKey(const ValueKey('checkout_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Struk Transaksi'), findsOneWidget);
      expect(find.text('Pembayaran Berhasil'), findsOneWidget);
      expect(find.textContaining('KD3006-00001'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('receipt_done_button')));
      await tester.pumpAndSettle();

      // 5. Verify saved receipt in Riwayat tab
      await tester.tap(find.text('Riwayat').first);
      await tester.pumpAndSettle();

      expect(find.text('KD3006-00001'), findsOneWidget);
      expect(find.text('1 transaksi selesai'), findsOneWidget);

      // 6. Logout cleanly from Profil tab
      await tester.tap(find.text('Profil').first);
      await tester.pumpAndSettle();

      expect(find.text('kasir@toko3006.id'), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('settings_logout_button')),
      );
      await tester.tap(find.byKey(const ValueKey('settings_logout_button')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey('settings_confirm_logout_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('login_submit_button')), findsOneWidget);
    },
  );
}
