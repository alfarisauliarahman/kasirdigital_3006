import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/cart_item.dart';
import '../models/catalog_product.dart';
import '../models/sale_transaction.dart';
import '../models/store_product.dart';

/// Persistence contract for user-owned store products, receipts, and catalog cache.
abstract class LocalDatabaseRepository {
  Future<List<StoreProduct>> listStoreProducts(
    String ownerUid, {
    String? query,
  });

  Future<StoreProduct?> findStoreProductByCatalogId(
    String ownerUid,
    String catalogProductId,
  );

  Future<StoreProduct> saveStoreProduct(StoreProduct product);

  Future<void> deleteStoreProduct(String ownerUid, int id);

  Future<SaleTransaction> saveCashSale({
    required String ownerUid,
    required List<CartItem> items,
    required int amountPaid,
    DateTime? now,
  });

  Future<List<SaleTransaction>> listSalesByDate(
    String ownerUid,
    DateTime localDate,
  );

  Future<SaleTransaction?> getReceipt(String ownerUid, int saleId);

  Future<void> saveCatalogPageCache(CatalogPage page);

  Future<CatalogPage?> loadCatalogPageCache(int page);

  Future<void> saveCatalogCategoriesCache(List<CatalogCategory> categories);

  Future<List<CatalogCategory>> loadCatalogCategoriesCache();
}

/// SQLite-backed [LocalDatabaseRepository] using `sqflite`.
class SqfliteDatabaseService implements LocalDatabaseRepository {
  SqfliteDatabaseService({
    this._databaseFactory,
    this._databasePath,
  });

  static const String databaseName = 'kasir_digital_3006.db';
  static const int databaseVersion = 2;
  static const String _catalogCategoriesCacheKey = 'categories';

  final DatabaseFactory? _databaseFactory;
  final String? _databasePath;
  Database? _db;

  Future<Database> _getDb() async {
    final existing = _db;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final factory = _databaseFactory ?? databaseFactory;
    final path =
        _databasePath ?? p.join(await getDatabasesPath(), databaseName);

    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: databaseVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE store_products (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              owner_uid TEXT NOT NULL CHECK(length(trim(owner_uid)) > 0),
              catalog_product_id TEXT NOT NULL,
              sku TEXT NOT NULL DEFAULT '',
              name TEXT NOT NULL CHECK(length(trim(name)) > 0),
              reference_price INTEGER CHECK(reference_price IS NULL OR reference_price >= 0),
              sale_price INTEGER NOT NULL CHECK(sale_price > 0),
              unit_label TEXT NOT NULL DEFAULT 'pcs',
              quantity_label TEXT,
              image_url TEXT,
              category_key TEXT,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL,
              UNIQUE(owner_uid, catalog_product_id)
            )
          ''');

          await db.execute('''
            CREATE TABLE sale_transactions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              owner_uid TEXT NOT NULL CHECK(length(trim(owner_uid)) > 0),
              created_at TEXT NOT NULL,
              total INTEGER NOT NULL CHECK(total > 0),
              amount_paid INTEGER NOT NULL CHECK(amount_paid >= total),
              change_amount INTEGER NOT NULL CHECK(change_amount = amount_paid - total)
            )
          ''');

          await db.execute('''
            CREATE TABLE sale_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              transaction_id INTEGER NOT NULL
                REFERENCES sale_transactions(id) ON DELETE CASCADE,
              store_product_id INTEGER
                REFERENCES store_products(id) ON DELETE SET NULL,
              catalog_product_id TEXT,
              name_snapshot TEXT NOT NULL CHECK(length(trim(name_snapshot)) > 0),
              sku_snapshot TEXT,
              unit_label_snapshot TEXT NOT NULL,
              unit_price INTEGER NOT NULL CHECK(unit_price > 0),
              quantity INTEGER NOT NULL CHECK(quantity >= 1),
              subtotal INTEGER NOT NULL CHECK(subtotal = unit_price * quantity)
            )
          ''');

          await db.execute(
            'CREATE INDEX idx_store_owner_name ON store_products(owner_uid, name)',
          );
          await db.execute(
            'CREATE INDEX idx_sales_owner_date ON sale_transactions(owner_uid, created_at)',
          );
          await db.execute(
            'CREATE INDEX idx_items_transaction ON sale_items(transaction_id)',
          );
          await db.execute(
            'CREATE INDEX idx_items_store_product ON sale_items(store_product_id)',
          );
          await _createCatalogCacheTable(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createCatalogCacheTable(db);
          }
        },
      ),
    );

    _db = db;
    return db;
  }

  Future<void> _createCatalogCacheTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS catalog_cache (
        cache_key TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  /// Closes the underlying SQLite connection (used primarily in tests).
  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }

  String _escapeLike(String input) {
    return input
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
  }

  @override
  Future<List<StoreProduct>> listStoreProducts(
    String ownerUid, {
    String? query,
  }) async {
    final uid = ownerUid.trim();
    if (uid.isEmpty) return const [];

    final db = await _getDb();
    final trimmedQuery = query?.trim() ?? '';

    final List<Map<String, Object?>> rows;
    if (trimmedQuery.isEmpty) {
      rows = await db.query(
        'store_products',
        where: 'owner_uid = ?',
        whereArgs: [uid],
        orderBy: 'updated_at DESC, id DESC',
      );
    } else {
      final pattern = '%${_escapeLike(trimmedQuery)}%';
      rows = await db.query(
        'store_products',
        where:
            "owner_uid = ? AND (name LIKE ? ESCAPE '\\' OR sku LIKE ? ESCAPE '\\')",
        whereArgs: [uid, pattern, pattern],
        orderBy: 'updated_at DESC, id DESC',
      );
    }

    return List.unmodifiable(rows.map(StoreProduct.fromMap));
  }

  @override
  Future<StoreProduct?> findStoreProductByCatalogId(
    String ownerUid,
    String catalogProductId,
  ) async {
    final uid = ownerUid.trim();
    if (uid.isEmpty) return null;

    final db = await _getDb();
    final rows = await db.query(
      'store_products',
      where: 'owner_uid = ? AND catalog_product_id = ?',
      whereArgs: [uid, catalogProductId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return StoreProduct.fromMap(rows.first);
  }

  @override
  Future<StoreProduct> saveStoreProduct(StoreProduct product) async {
    if (product.ownerUid.trim().isEmpty) {
      throw ArgumentError.value(product.ownerUid, 'ownerUid', 'Must not be empty');
    }
    if (product.name.trim().isEmpty) {
      throw ArgumentError.value(product.name, 'name', 'Must not be empty');
    }
    if (product.salePrice <= 0) {
      throw ArgumentError.value(
        product.salePrice,
        'salePrice',
        'Must be greater than zero',
      );
    }
    if (product.unitLabel.trim().isEmpty) {
      throw ArgumentError.value(
        product.unitLabel,
        'unitLabel',
        'Must not be empty',
      );
    }

    final db = await _getDb();
    final nowUtc = DateTime.now().toUtc();

    if (product.id != null) {
      final updated = product.copyWith(updatedAt: nowUtc);
      final count = await db.update(
        'store_products',
        {
          'sku': updated.sku,
          'name': updated.name.trim(),
          'reference_price': updated.referencePrice,
          'sale_price': updated.salePrice,
          'unit_label': updated.unitLabel.trim(),
          'quantity_label': updated.quantityLabel,
          'image_url': updated.imageUrl,
          'category_key': updated.categoryKey,
          'updated_at': updated.updatedAt.toUtc().toIso8601String(),
        },
        where: 'id = ? AND owner_uid = ?',
        whereArgs: [updated.id, updated.ownerUid],
      );
      if (count == 0) {
        throw StateError('Store product not found for update');
      }
      return updated;
    }

    final existing = await findStoreProductByCatalogId(
      product.ownerUid,
      product.catalogProductId,
    );
    if (existing != null) {
      final merged = existing.copyWith(
        sku: product.sku,
        name: product.name.trim(),
        referencePrice: product.referencePrice,
        clearReferencePrice: product.referencePrice == null,
        salePrice: product.salePrice,
        unitLabel: product.unitLabel.trim(),
        quantityLabel: product.quantityLabel,
        clearQuantityLabel: product.quantityLabel == null,
        imageUrl: product.imageUrl,
        clearImageUrl: product.imageUrl == null,
        categoryKey: product.categoryKey,
        clearCategoryKey: product.categoryKey == null,
        updatedAt: nowUtc,
      );
      return saveStoreProduct(merged);
    }

    final toInsert = product.copyWith(
      name: product.name.trim(),
      unitLabel: product.unitLabel.trim(),
      createdAt: product.createdAt,
      updatedAt: nowUtc,
    );
    final insertedId = await db.insert(
      'store_products',
      toInsert.toMap()..remove('id'),
    );
    return toInsert.copyWith(id: insertedId);
  }

  @override
  Future<void> deleteStoreProduct(String ownerUid, int id) async {
    final db = await _getDb();
    await db.delete(
      'store_products',
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [id, ownerUid],
    );
  }

  @override
  Future<SaleTransaction> saveCashSale({
    required String ownerUid,
    required List<CartItem> items,
    required int amountPaid,
    DateTime? now,
  }) async {
    final uid = ownerUid.trim();
    if (uid.isEmpty) {
      throw ArgumentError.value(ownerUid, 'ownerUid', 'Must not be empty');
    }
    if (items.isEmpty) {
      throw ArgumentError('Cart items cannot be empty');
    }

    var total = 0;
    for (final item in items) {
      if (item.storeProduct.ownerUid != uid) {
        throw ArgumentError('StoreProduct ownerUid does not match sale ownerUid');
      }
      if (item.quantity < 1) {
        throw ArgumentError('Item quantity must be at least 1');
      }
      if (item.storeProduct.salePrice <= 0) {
        throw ArgumentError('Item unit price must be positive');
      }
      total += item.subtotal;
    }

    if (total <= 0) {
      throw ArgumentError('Sale total must be positive');
    }
    if (amountPaid < total) {
      throw ArgumentError('Amount paid cannot be less than total');
    }

    final changeAmount = amountPaid - total;
    final createdAt = (now ?? DateTime.now()).toUtc();
    final createdAtIso = createdAt.toIso8601String();

    final db = await _getDb();
    return db.transaction((txn) async {
      final transactionId = await txn.insert('sale_transactions', {
        'owner_uid': uid,
        'created_at': createdAtIso,
        'total': total,
        'amount_paid': amountPaid,
        'change_amount': changeAmount,
      });

      final savedItems = <SaleItem>[];
      for (final cartItem in items) {
        final product = cartItem.storeProduct;
        final subtotal = cartItem.subtotal;
        final itemMap = <String, Object?>{
          'transaction_id': transactionId,
          'store_product_id': product.id,
          'catalog_product_id': product.catalogProductId,
          'name_snapshot': product.name,
          'sku_snapshot': product.sku,
          'unit_label_snapshot': product.unitLabel,
          'unit_price': product.salePrice,
          'quantity': cartItem.quantity,
          'subtotal': subtotal,
        };
        final itemId = await txn.insert('sale_items', itemMap);
        savedItems.add(
          SaleItem(
            id: itemId,
            transactionId: transactionId,
            storeProductId: product.id,
            catalogProductId: product.catalogProductId,
            nameSnapshot: product.name,
            skuSnapshot: product.sku,
            unitLabelSnapshot: product.unitLabel,
            unitPrice: product.salePrice,
            quantity: cartItem.quantity,
            subtotal: subtotal,
          ),
        );
      }

      return SaleTransaction(
        id: transactionId,
        ownerUid: uid,
        createdAt: createdAt.toLocal(),
        total: total,
        amountPaid: amountPaid,
        changeAmount: changeAmount,
        items: List.unmodifiable(savedItems),
      );
    });
  }

  @override
  Future<List<SaleTransaction>> listSalesByDate(
    String ownerUid,
    DateTime localDate,
  ) async {
    final uid = ownerUid.trim();
    if (uid.isEmpty) return const [];

    final startLocal = DateTime(localDate.year, localDate.month, localDate.day);
    final endLocal = DateTime(
      localDate.year,
      localDate.month,
      localDate.day + 1,
    );

    final db = await _getDb();
    final headerRows = await db.query(
      'sale_transactions',
      where: 'owner_uid = ? AND created_at >= ? AND created_at < ?',
      whereArgs: [
        uid,
        startLocal.toUtc().toIso8601String(),
        endLocal.toUtc().toIso8601String(),
      ],
      orderBy: 'created_at DESC, id DESC',
    );

    if (headerRows.isEmpty) return const [];

    final ids = headerRows.map((row) => row['id']! as int).toList();
    final placeholders = List.filled(ids.length, '?').join(', ');
    final itemRows = await db.query(
      'sale_items',
      where: 'transaction_id IN ($placeholders)',
      whereArgs: ids,
      orderBy: 'id ASC',
    );

    final itemsByTx = <int, List<SaleItem>>{};
    for (final row in itemRows) {
      final item = SaleItem.fromMap(row);
      final txId = item.transactionId!;
      itemsByTx.putIfAbsent(txId, () => []).add(item);
    }

    return List.unmodifiable(
      headerRows.map((row) {
        final txId = row['id']! as int;
        return SaleTransaction.fromMap(row, items: itemsByTx[txId] ?? const []);
      }),
    );
  }

  @override
  Future<SaleTransaction?> getReceipt(String ownerUid, int saleId) async {
    final uid = ownerUid.trim();
    if (uid.isEmpty) return null;

    final db = await _getDb();
    final headerRows = await db.query(
      'sale_transactions',
      where: 'id = ? AND owner_uid = ?',
      whereArgs: [saleId, uid],
      limit: 1,
    );
    if (headerRows.isEmpty) return null;

    final itemRows = await db.query(
      'sale_items',
      where: 'transaction_id = ?',
      whereArgs: [saleId],
      orderBy: 'id ASC',
    );

    return SaleTransaction.fromMap(
      headerRows.first,
      items: itemRows.map(SaleItem.fromMap).toList(),
    );
  }

  @override
  Future<void> saveCatalogPageCache(CatalogPage page) async {
    final db = await _getDb();
    await db.insert(
      'catalog_cache',
      {
        'cache_key': 'page_${page.page}',
        'payload_json': jsonEncode(page.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<CatalogPage?> loadCatalogPageCache(int page) async {
    if (page < 1) return null;
    final db = await _getDb();
    final rows = await db.query(
      'catalog_cache',
      columns: const ['payload_json'],
      where: 'cache_key = ?',
      whereArgs: ['page_$page'],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    try {
      final raw = rows.first['payload_json'];
      if (raw is! String) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return CatalogPage.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCatalogCategoriesCache(
    List<CatalogCategory> categories,
  ) async {
    final db = await _getDb();
    await db.insert(
      'catalog_cache',
      {
        'cache_key': _catalogCategoriesCacheKey,
        'payload_json': jsonEncode(
          categories.map((c) => c.toJson()).toList(growable: false),
        ),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<CatalogCategory>> loadCatalogCategoriesCache() async {
    final db = await _getDb();
    final rows = await db.query(
      'catalog_cache',
      columns: const ['payload_json'],
      where: 'cache_key = ?',
      whereArgs: [_catalogCategoriesCacheKey],
      limit: 1,
    );
    if (rows.isEmpty) return const [];

    try {
      final raw = rows.first['payload_json'];
      if (raw is! String) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      final result = <CatalogCategory>[];
      for (final item in decoded) {
        if (item is Map<String, dynamic>) {
          result.add(CatalogCategory.fromJson(item));
        }
      }
      return List.unmodifiable(result);
    } catch (_) {
      return const [];
    }
  }
}
