/// Immutable snapshot of a single sold line item saved in SQLite.
class SaleItem {
  const SaleItem({
    this.id,
    this.transactionId,
    this.storeProductId,
    this.catalogProductId,
    required this.nameSnapshot,
    this.skuSnapshot,
    required this.unitLabelSnapshot,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
  });

  final int? id;
  final int? transactionId;
  final int? storeProductId;
  final String? catalogProductId;
  final String nameSnapshot;
  final String? skuSnapshot;
  final String unitLabelSnapshot;
  final int unitPrice;
  final int quantity;
  final int subtotal;

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      if (transactionId != null) 'transaction_id': transactionId,
      'store_product_id': storeProductId,
      'catalog_product_id': catalogProductId,
      'name_snapshot': nameSnapshot,
      'sku_snapshot': skuSnapshot,
      'unit_label_snapshot': unitLabelSnapshot,
      'unit_price': unitPrice,
      'quantity': quantity,
      'subtotal': subtotal,
    };
  }

  factory SaleItem.fromMap(Map<String, Object?> map) {
    return SaleItem(
      id: map['id'] as int?,
      transactionId: map['transaction_id'] as int?,
      storeProductId: map['store_product_id'] as int?,
      catalogProductId: map['catalog_product_id'] as String?,
      nameSnapshot: map['name_snapshot']! as String,
      skuSnapshot: map['sku_snapshot'] as String?,
      unitLabelSnapshot: map['unit_label_snapshot']! as String,
      unitPrice: map['unit_price']! as int,
      quantity: map['quantity']! as int,
      subtotal: map['subtotal']! as int,
    );
  }
}

/// Completed cash sale header and its snapshot items.
class SaleTransaction {
  const SaleTransaction({
    required this.id,
    required this.ownerUid,
    required this.createdAt,
    required this.total,
    required this.amountPaid,
    required this.changeAmount,
    required this.items,
  });

  final int id;
  final String ownerUid;
  final DateTime createdAt;
  final int total;
  final int amountPaid;
  final int changeAmount;
  final List<SaleItem> items;

  String get receiptNumber => 'KD3006-${id.toString().padLeft(5, '0')}';

  factory SaleTransaction.fromMap(
    Map<String, Object?> map, {
    List<SaleItem> items = const [],
  }) {
    return SaleTransaction(
      id: map['id']! as int,
      ownerUid: map['owner_uid']! as String,
      createdAt: DateTime.parse(map['created_at']! as String).toLocal(),
      total: map['total']! as int,
      amountPaid: map['amount_paid']! as int,
      changeAmount: map['change_amount']! as int,
      items: List.unmodifiable(items),
    );
  }
}
