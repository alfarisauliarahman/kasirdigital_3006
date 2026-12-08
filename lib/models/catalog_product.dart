/// Read-only product entry from the online reference catalog API.
class CatalogProduct {
  const CatalogProduct({
    required this.id,
    required this.sku,
    required this.name,
    required this.price,
    this.originalPrice,
    required this.currency,
    this.categoryKey,
    this.category,
    this.quantityText = const [],
    this.imageUrl,
  });

  final String id;
  final String sku;
  final String name;
  final int price;
  final int? originalPrice;
  final String currency;
  final String? categoryKey;
  final String? category;
  final List<String> quantityText;
  final String? imageUrl;

  /// First extracted package/unit text if available.
  String? get primaryQuantityText =>
      quantityText.isNotEmpty ? quantityText.first : null;

  factory CatalogProduct.fromJson(Map<String, dynamic> json) {
    final id = _requireNonEmptyString(json['id'], 'id');
    final name = _requireNonEmptyString(json['name'], 'name');
    final price = _requireNonNegativeInt(json['price'], 'price');

    final rawSku = json['sku'];
    final String sku;
    if (rawSku == null) {
      sku = '';
    } else if (rawSku is String) {
      sku = rawSku.trim();
    } else {
      throw const FormatException('Invalid product sku');
    }

    final originalPrice = _optionalNonNegativeInt(
      json['original_price'] ?? json['originalPrice'],
    );
    final rawCurrency = _optionalString(json['currency']);
    final currency = rawCurrency ?? 'IDR';
    final categoryKey = _optionalString(
      json['category_key'] ?? json['categoryKey'],
    );
    final category = _optionalString(json['category']);
    final quantityText = _parseStringList(
      json['quantity_text'] ?? json['quantityText'],
    );
    final imageUrl = _optionalString(json['image_url'] ?? json['imageUrl']);

    return CatalogProduct(
      id: id,
      sku: sku,
      name: name,
      price: price,
      originalPrice: originalPrice,
      currency: currency,
      categoryKey: categoryKey,
      category: category,
      quantityText: quantityText,
      imageUrl: imageUrl,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'sku': sku,
    'name': name,
    'price': price,
    'original_price': originalPrice,
    'currency': currency,
    'category_key': categoryKey,
    'category': category,
    'quantity_text': quantityText,
    'image_url': imageUrl,
  };
}

/// Paginated response envelope from `/pages/{page}.json`.
class CatalogPage {
  const CatalogPage({
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    this.nextPage,
    required this.products,
  });

  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final int? nextPage;
  final List<CatalogProduct> products;

  factory CatalogPage.fromJson(Map<String, dynamic> json) {
    final rawProducts = json['products'];
    if (rawProducts is! List) {
      throw const FormatException('Missing or invalid products array');
    }

    final products = <CatalogProduct>[];
    for (final item in rawProducts) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid product entry in products array');
      }
      products.add(CatalogProduct.fromJson(item));
    }

    final page = json['page'] == null
        ? 1
        : _requireNonNegativeInt(json['page'], 'page');
    final limit = json['limit'] == null
        ? 20
        : _requirePositiveInt(json['limit'], 'limit');
    final total = json['total'] == null
        ? products.length
        : _requireNonNegativeInt(json['total'], 'total');

    final rawTotalPages = json['total_pages'] ?? json['totalPages'];
    final totalPages = rawTotalPages == null
        ? (total == 0 ? 0 : (total / limit).ceil())
        : _requireNonNegativeInt(rawTotalPages, 'total_pages');

    final rawNextPage = json['next_page'] ?? json['nextPage'];
    final nextPage = rawNextPage == null
        ? null
        : _requirePositiveInt(rawNextPage, 'next_page');

    return CatalogPage(
      page: page,
      limit: limit,
      total: total,
      totalPages: totalPages,
      nextPage: nextPage,
      products: List.unmodifiable(products),
    );
  }

  Map<String, dynamic> toJson() => {
    'page': page,
    'limit': limit,
    'total': total,
    'total_pages': totalPages,
    'next_page': nextPage,
    'products': products.map((p) => p.toJson()).toList(growable: false),
  };
}

/// Category summary item from `/categories.json`.
class CatalogCategory {
  const CatalogCategory({
    required this.key,
    required this.name,
    required this.productCount,
  });

  final String key;
  final String name;
  final int productCount;

  factory CatalogCategory.fromJson(Map<String, dynamic> json) {
    final key = _requireNonEmptyString(json['key'], 'key');
    final name = _optionalString(json['name']) ?? key;
    final rawCount = json['product_count'] ?? json['productCount'];
    final productCount = rawCount == null
        ? 0
        : _requireNonNegativeInt(rawCount, 'product_count');

    return CatalogCategory(key: key, name: name, productCount: productCount);
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'name': name,
    'product_count': productCount,
  };
}

String _requireNonEmptyString(Object? value, String field) {
  if (value is! String || value.trim().isEmpty) {
    throw FormatException('Missing or invalid $field');
  }
  return value.trim();
}

String? _optionalString(Object? value) {
  if (value is! String) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

int _requireNonNegativeInt(Object? value, String field) {
  final parsed = _toIntegralInt(value);
  if (parsed == null || parsed < 0) {
    throw FormatException('Missing or invalid $field');
  }
  return parsed;
}

int _requirePositiveInt(Object? value, String field) {
  final parsed = _toIntegralInt(value);
  if (parsed == null || parsed <= 0) {
    throw FormatException('Missing or invalid $field');
  }
  return parsed;
}

int? _optionalNonNegativeInt(Object? value) {
  if (value == null) return null;
  final parsed = _toIntegralInt(value);
  if (parsed == null || parsed < 0) return null;
  return parsed;
}

int? _toIntegralInt(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  return null;
}

List<String> _parseStringList(Object? value) {
  if (value is! List) return const [];
  final result = <String>[];
  for (final element in value) {
    if (element is String) {
      final trimmed = element.trim();
      if (trimmed.isNotEmpty) {
        result.add(trimmed);
      }
    }
  }
  return List.unmodifiable(result);
}
