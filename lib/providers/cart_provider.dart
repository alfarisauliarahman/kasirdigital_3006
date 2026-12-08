import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../models/sale_transaction.dart';
import '../models/store_product.dart';
import '../services/database_service.dart';

/// Manages the active POS cart and atomic cash checkout persistence.
class CartProvider extends ChangeNotifier {
  CartProvider({
    required this._db,
    required this._ownerUid,
  });

  final LocalDatabaseRepository _db;
  final String _ownerUid;

  final List<CartItem> _items = [];
  bool _isSaving = false;
  String? _errorMessage;
  bool _disposed = false;

  List<CartItem> get items => List.unmodifiable(_items);

  int get totalItems => _items.fold(0, (sum, item) => sum + item.quantity);

  int get totalAmount => _items.fold(0, (sum, item) => sum + item.subtotal);

  bool get isSaving => _isSaving;

  String? get errorMessage => _errorMessage;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Adds a [StoreProduct] to the cart or increments its quantity if present.
  void addProduct(StoreProduct product) {
    final productId = product.id;
    if (productId == null) {
      throw ArgumentError('StoreProduct must have a persisted id');
    }

    _errorMessage = null;
    final index = _items.indexWhere((item) => item.storeProduct.id == productId);
    if (index >= 0) {
      final existing = _items[index];
      _items[index] = existing.copyWith(
        storeProduct: product,
        quantity: existing.quantity + 1,
      );
    } else {
      _items.add(CartItem(storeProduct: product, quantity: 1));
    }
    _safeNotify();
  }

  /// Increments quantity for the cart item matching [storeProductId].
  void increment(int storeProductId) {
    final index = _items.indexWhere(
      (item) => item.storeProduct.id == storeProductId,
    );
    if (index < 0) return;
    _errorMessage = null;
    _items[index] = _items[index].copyWith(
      quantity: _items[index].quantity + 1,
    );
    _safeNotify();
  }

  /// Decrements quantity for [storeProductId], removing it if quantity hits 0.
  void decrement(int storeProductId) {
    final index = _items.indexWhere(
      (item) => item.storeProduct.id == storeProductId,
    );
    if (index < 0) return;
    _errorMessage = null;
    final currentQty = _items[index].quantity;
    if (currentQty <= 1) {
      _items.removeAt(index);
    } else {
      _items[index] = _items[index].copyWith(quantity: currentQty - 1);
    }
    _safeNotify();
  }

  /// Removes the line item matching [storeProductId] from the cart.
  void removeItem(int storeProductId) {
    final removedCount = _items.length;
    _items.removeWhere((item) => item.storeProduct.id == storeProductId);
    if (_items.length != removedCount) {
      _errorMessage = null;
      _safeNotify();
    }
  }

  /// Updates the cached [StoreProduct] snapshot for any matching line item in the cart.
  void syncProduct(StoreProduct product) {
    final productId = product.id;
    if (productId == null) return;
    final index = _items.indexWhere((item) => item.storeProduct.id == productId);
    if (index < 0) return;
    _items[index] = _items[index].copyWith(storeProduct: product);
    _errorMessage = null;
    _safeNotify();
  }

  /// Empties the cart.
  void clear() {
    if (_items.isEmpty && _errorMessage == null) return;
    _items.clear();
    _errorMessage = null;
    _safeNotify();
  }

  /// Commits a cash sale to SQLite and clears the cart only after success.
  Future<SaleTransaction> checkoutCash(int amountPaid) async {
    if (_isSaving) {
      throw StateError('Transaksi sedang diproses.');
    }
    if (_items.isEmpty) {
      _errorMessage = 'Keranjang masih kosong.';
      _safeNotify();
      throw StateError('Keranjang masih kosong.');
    }
    if (amountPaid < totalAmount) {
      _errorMessage = 'Nominal bayar kurang dari total belanja.';
      _safeNotify();
      throw ArgumentError('Nominal bayar kurang dari total belanja.');
    }

    _isSaving = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final transaction = await _db.saveCashSale(
        ownerUid: _ownerUid,
        items: List<CartItem>.of(_items),
        amountPaid: amountPaid,
      );
      if (!_disposed) {
        _items.clear();
        _isSaving = false;
        _errorMessage = null;
        _safeNotify();
      }
      return transaction;
    } catch (e) {
      if (!_disposed) {
        _isSaving = false;
        _errorMessage = 'Gagal menyimpan transaksi. Coba lagi.';
        _safeNotify();
      }
      rethrow;
    }
  }
}
