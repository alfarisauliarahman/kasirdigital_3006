import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/catalog_product.dart';

/// Categorized errors produced by [CatalogApi].
enum CatalogErrorKind { network, timeout, server, notFound, badRequest, invalidData }

/// Domain exception thrown by [CatalogApi] implementations.
class CatalogApiException implements Exception {
  const CatalogApiException({
    required this.kind,
    required this.message,
    this.statusCode,
    required this.retryable,
  });

  final CatalogErrorKind kind;
  final String message;
  final int? statusCode;
  final bool retryable;

  @override
  String toString() =>
      'CatalogApiException($kind, statusCode: $statusCode, message: $message)';
}

/// Read-only online catalog contract.
abstract class CatalogApi {
  Future<CatalogPage> fetchPage(int page);
  Future<List<CatalogCategory>> fetchCategories();
  Future<List<CatalogProduct>> fetchByCategory(String categoryKey);
  Future<List<CatalogProduct>> searchProducts(String query);
  Future<CatalogProduct?> lookupExternalBarcode(String code);
  void clearSearchCache();
}

/// HTTP client backed by static JSON endpoints for the product catalog.
class HttpCatalogApiService implements CatalogApi {
  HttpCatalogApiService({
    required this._client,
    required String baseUrl,
    this.timeout = const Duration(seconds: 10),
    this.searchTimeout = const Duration(seconds: 30),
  }) : _baseUri = _normalizeBaseUri(baseUrl);

  final http.Client _client;
  final Uri _baseUri;
  final Duration timeout;
  final Duration searchTimeout;

  List<CatalogProduct>? _cachedProducts;

  static Uri _normalizeBaseUri(String baseUrl) {
    final trimmed = baseUrl.trim();
    final cleaned = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    return Uri.parse(cleaned);
  }

  Uri _buildEndpointUri(List<String> segments) {
    return _baseUri.replace(
      pathSegments: [
        ..._baseUri.pathSegments.where((s) => s.isNotEmpty),
        ...segments,
      ],
    );
  }

  Future<Object?> _getJson(Uri uri, {Duration? requestTimeout}) async {
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(requestTimeout ?? timeout);
    } on TimeoutException {
      throw const CatalogApiException(
        kind: CatalogErrorKind.timeout,
        message: 'Permintaan katalog habis waktu. Coba lagi.',
        retryable: true,
      );
    } on http.ClientException {
      throw const CatalogApiException(
        kind: CatalogErrorKind.network,
        message: 'Tidak dapat terhubung ke server katalog. Periksa koneksi Anda.',
        retryable: true,
      );
    }

    final statusCode = response.statusCode;
    if (statusCode < 200 || statusCode >= 300) {
      if (statusCode == 404) {
        throw const CatalogApiException(
          kind: CatalogErrorKind.notFound,
          message: 'Data katalog tidak ditemukan.',
          statusCode: 404,
          retryable: false,
        );
      }
      if (statusCode == 400) {
        throw const CatalogApiException(
          kind: CatalogErrorKind.badRequest,
          message: 'Permintaan katalog tidak valid.',
          statusCode: 400,
          retryable: false,
        );
      }
      if (statusCode >= 500 && statusCode <= 599) {
        throw CatalogApiException(
          kind: CatalogErrorKind.server,
          message: 'Server katalog sedang bermasalah. Coba lagi nanti.',
          statusCode: statusCode,
          retryable: true,
        );
      }
      throw CatalogApiException(
        kind: CatalogErrorKind.server,
        message: 'Gagal memuat katalog (kode $statusCode).',
        statusCode: statusCode,
        retryable: false,
      );
    }

    if (statusCode == 204 || response.body.trim().isEmpty) {
      throw CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Respons katalog kosong.',
        statusCode: statusCode,
        retryable: false,
      );
    }

    try {
      return jsonDecode(response.body);
    } on FormatException {
      throw CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Format JSON katalog tidak valid.',
        statusCode: statusCode,
        retryable: false,
      );
    }
  }

  List<CatalogProduct> _parseProductList(Object? decoded) {
    final List<dynamic> rawList;
    if (decoded is List<dynamic>) {
      rawList = decoded;
    } else if (decoded is Map<String, dynamic> &&
        decoded['products'] is List<dynamic>) {
      rawList = decoded['products'] as List<dynamic>;
    } else {
      throw const FormatException('Expected product list or products envelope');
    }

    final products = <CatalogProduct>[];
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Invalid product item');
      }
      products.add(CatalogProduct.fromJson(item));
    }
    return List.unmodifiable(products);
  }

  @override
  Future<CatalogPage> fetchPage(int page) async {
    if (page < 1) {
      throw const CatalogApiException(
        kind: CatalogErrorKind.badRequest,
        message: 'Nomor halaman harus minimal 1.',
        retryable: false,
      );
    }

    final uri = _buildEndpointUri(['pages', '$page.json']);
    final decoded = await _getJson(uri);
    try {
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('CatalogPage root must be a JSON object');
      }
      return CatalogPage.fromJson(decoded);
    } on FormatException {
      throw const CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Struktur halaman katalog tidak valid.',
        retryable: false,
      );
    } on TypeError {
      throw const CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Tipe data halaman katalog tidak sesuai.',
        retryable: false,
      );
    }
  }

  @override
  Future<List<CatalogCategory>> fetchCategories() async {
    final uri = _buildEndpointUri(['categories.json']);
    final decoded = await _getJson(uri);
    try {
      final List<dynamic> rawList;
      if (decoded is List<dynamic>) {
        rawList = decoded;
      } else if (decoded is Map<String, dynamic> &&
          decoded['categories'] is List<dynamic>) {
        rawList = decoded['categories'] as List<dynamic>;
      } else {
        throw const FormatException('Invalid categories envelope');
      }

      final categories = <CatalogCategory>[];
      for (final item in rawList) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid category item');
        }
        categories.add(CatalogCategory.fromJson(item));
      }
      return List.unmodifiable(categories);
    } on FormatException {
      throw const CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Struktur kategori katalog tidak valid.',
        retryable: false,
      );
    } on TypeError {
      throw const CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Tipe data kategori katalog tidak sesuai.',
        retryable: false,
      );
    }
  }

  @override
  Future<List<CatalogProduct>> fetchByCategory(String categoryKey) async {
    final trimmedKey = categoryKey.trim();
    if (trimmedKey.isEmpty) {
      throw const CatalogApiException(
        kind: CatalogErrorKind.badRequest,
        message: 'Kunci kategori tidak boleh kosong.',
        retryable: false,
      );
    }

    final uri = _buildEndpointUri([
      'by-category',
      '${Uri.encodeComponent(trimmedKey)}.json',
    ]);
    final decoded = await _getJson(uri);
    try {
      return _parseProductList(decoded);
    } on FormatException {
      throw const CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Struktur produk kategori tidak valid.',
        retryable: false,
      );
    } on TypeError {
      throw const CatalogApiException(
        kind: CatalogErrorKind.invalidData,
        message: 'Tipe data produk kategori tidak sesuai.',
        retryable: false,
      );
    }
  }

  @override
  Future<List<CatalogProduct>> searchProducts(String query) async {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return const [];
    }

    var cached = _cachedProducts;
    if (cached == null) {
      final uri = _buildEndpointUri(['products.json']);
      final decoded = await _getJson(uri, requestTimeout: searchTimeout);
      try {
        cached = _parseProductList(decoded);
        _cachedProducts = cached;
      } on FormatException {
        throw const CatalogApiException(
          kind: CatalogErrorKind.invalidData,
          message: 'Struktur daftar produk pencarian tidak valid.',
          retryable: false,
        );
      } on TypeError {
        throw const CatalogApiException(
          kind: CatalogErrorKind.invalidData,
          message: 'Tipe data daftar produk pencarian tidak sesuai.',
          retryable: false,
        );
      }
    }

    final queryDigits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    final strippedDigits = queryDigits.length >= 6
        ? queryDigits.replaceFirst(RegExp(r'^0+'), '')
        : '';

    final matches = cached.where((product) {
      final skuLower = product.sku.toLowerCase();
      if (product.name.toLowerCase().contains(normalized) ||
          skuLower.contains(normalized)) {
        return true;
      }
      if (strippedDigits.isNotEmpty) {
        final skuDigits = skuLower.replaceAll(RegExp(r'[^0-9]'), '');
        if (skuDigits.isNotEmpty) {
          final strippedSku = skuDigits.replaceFirst(RegExp(r'^0+'), '');
          if (strippedSku == strippedDigits ||
              skuDigits.contains(strippedDigits)) {
            return true;
          }
        }
      }
      return false;
    }).toList();
    return List.unmodifiable(matches);
  }

  @override
  Future<CatalogProduct?> lookupExternalBarcode(String code) async {
    final cleanCode = code.trim();
    if (!RegExp(r'^\d{8,14}$').hasMatch(cleanCode)) return null;
    final candidates = <String>[
      cleanCode,
      if (cleanCode.length == 12) '0$cleanCode',
    ];
    try {
      for (final candidateCode in candidates) {
        final uri = Uri.https(
          'world.openfoodfacts.org',
          '/api/v2/product/$candidateCode.json',
          const {'fields': 'code,product_name,brands,quantity,image_url'},
        );
        final response = await _client
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 5));
        if (response.statusCode != 200) continue;
        final decoded = jsonDecode(response.body);
        if (decoded is! Map<String, dynamic> || decoded['status'] != 1) {
          continue;
        }
        final rawProduct = decoded['product'];
        if (rawProduct is! Map<String, dynamic>) continue;
        final rawName = (rawProduct['product_name'] ?? '').toString().trim();
        final rawBrand = (rawProduct['brands'] ?? '')
            .toString()
            .split(',')
            .first
            .trim();
        final rawQty = (rawProduct['quantity'] ?? '').toString().trim();
        final rawImg = (rawProduct['image_url'] ?? '').toString().trim();
        if (rawName.isEmpty) continue;

        final fullName =
            (rawBrand.isNotEmpty &&
                !rawName.toLowerCase().contains(rawBrand.toLowerCase()) &&
                rawName.length <= 24)
            ? '$rawBrand $rawName'
            : rawName;
        return CatalogProduct(
          id: 'off-$cleanCode',
          sku: cleanCode,
          name: fullName,
          price: 0,
          currency: 'IDR',
          quantityText: rawQty.isEmpty ? const [] : <String>[rawQty],
          imageUrl: rawImg.startsWith('http') ? rawImg : null,
        );
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  void clearSearchCache() {
    _cachedProducts = null;
  }
}
