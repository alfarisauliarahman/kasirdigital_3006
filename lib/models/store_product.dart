/// Local store product owned by a specific Firebase UID and stored in SQLite.
class StoreProduct {
  const StoreProduct({
    this.id,
    required this.ownerUid,
    required this.catalogProductId,
    required this.sku,
    required this.name,
    this.referencePrice,
    required this.salePrice,
    required this.unitLabel,
    this.quantityLabel,
    this.imageUrl,
    this.categoryKey,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String ownerUid;
  final String catalogProductId;
  final String sku;
  final String name;
  final int? referencePrice;
  final int salePrice;
  final String unitLabel;
  final String? quantityLabel;
  final String? imageUrl;
  final String? categoryKey;
  final DateTime createdAt;
  final DateTime updatedAt;

  StoreProduct copyWith({
    int? id,
    String? ownerUid,
    String? catalogProductId,
    String? sku,
    String? name,
    int? referencePrice,
    bool clearReferencePrice = false,
    int? salePrice,
    String? unitLabel,
    String? quantityLabel,
    bool clearQuantityLabel = false,
    String? imageUrl,
    bool clearImageUrl = false,
    String? categoryKey,
    bool clearCategoryKey = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StoreProduct(
      id: id ?? this.id,
      ownerUid: ownerUid ?? this.ownerUid,
      catalogProductId: catalogProductId ?? this.catalogProductId,
      sku: sku ?? this.sku,
      name: name ?? this.name,
      referencePrice: clearReferencePrice
          ? null
          : (referencePrice ?? this.referencePrice),
      salePrice: salePrice ?? this.salePrice,
      unitLabel: unitLabel ?? this.unitLabel,
      quantityLabel: clearQuantityLabel
          ? null
          : (quantityLabel ?? this.quantityLabel),
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      categoryKey: clearCategoryKey ? null : (categoryKey ?? this.categoryKey),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'owner_uid': ownerUid,
      'catalog_product_id': catalogProductId,
      'sku': sku,
      'name': name,
      'reference_price': referencePrice,
      'sale_price': salePrice,
      'unit_label': unitLabel,
      'quantity_label': quantityLabel,
      'image_url': imageUrl,
      'category_key': categoryKey,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory StoreProduct.fromMap(Map<String, Object?> map) {
    return StoreProduct(
      id: map['id'] as int?,
      ownerUid: map['owner_uid']! as String,
      catalogProductId: map['catalog_product_id']! as String,
      sku: (map['sku'] as String?) ?? '',
      name: map['name']! as String,
      referencePrice: map['reference_price'] as int?,
      salePrice: map['sale_price']! as int,
      unitLabel: (map['unit_label'] as String?) ?? 'pcs',
      quantityLabel: map['quantity_label'] as String?,
      imageUrl: map['image_url'] as String?,
      categoryKey: map['category_key'] as String?,
      createdAt: DateTime.parse(map['created_at']! as String).toLocal(),
      updatedAt: DateTime.parse(map['updated_at']! as String).toLocal(),
    );
  }
}
