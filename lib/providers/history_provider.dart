import 'package:flutter/foundation.dart';

import '../models/sale_transaction.dart';
import '../services/database_service.dart';

/// Manages daily sales history and receipt retrieval for the active user.
class HistoryProvider extends ChangeNotifier {
  HistoryProvider({
    required this._db,
    required this._ownerUid,
    DateTime? initialDate,
  }) : _selectedDate = _normalizeDate(initialDate ?? DateTime.now());

  final LocalDatabaseRepository _db;
  final String _ownerUid;

  DateTime _selectedDate;
  List<SaleTransaction> _sales = const [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _disposed = false;
  int _loadGeneration = 0;

  static DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime get selectedDate => _selectedDate;
  List<SaleTransaction> get sales => List.unmodifiable(_sales);
  int get dailyRevenue => _sales.fold(0, (sum, sale) => sum + sale.total);
  int get totalItemsSold => _sales.fold(
    0,
    (sum, sale) =>
        sum + sale.items.fold(0, (itemSum, item) => itemSum + item.quantity),
  );
  int get averageTransactionAmount =>
      _sales.isEmpty ? 0 : (dailyRevenue / _sales.length).round();
  bool get isSelectedToday => _selectedDate == _normalizeDate(DateTime.now());
  bool get isLoading => _isLoading;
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

  /// Loads all cash transactions for the given local calendar [date].
  Future<void> loadForDate(DateTime date) async {
    final normalized = _normalizeDate(date);
    _selectedDate = normalized;
    final gen = ++_loadGeneration;

    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final loaded = await _db.listSalesByDate(_ownerUid, normalized);
      if (_disposed || gen != _loadGeneration) return;
      _sales = loaded;
      _isLoading = false;
      _errorMessage = null;
      _safeNotify();
    } catch (_) {
      if (_disposed || gen != _loadGeneration) return;
      _isLoading = false;
      _errorMessage = 'Gagal memuat riwayat transaksi.';
      _safeNotify();
    }
  }

  /// Loads a single receipt owned by the active user, or `null` if missing.
  Future<SaleTransaction?> loadReceipt(int saleId) {
    return _db.getReceipt(_ownerUid, saleId);
  }
}
