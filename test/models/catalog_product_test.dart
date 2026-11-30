import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/models/catalog_product.dart';
import 'package:kasirdigital_3006/utils/currency_formatter.dart';

void main() {
  group('CatalogProduct.fromJson', () {
    test('parses complete JSON and keeps leading-zero SKU as String', () {
      final product = CatalogProduct.fromJson({
        'id': 'prod-1',
        'sku': '00123',
        'name': 'Beras Pulen 5kg',
        'price': 68000,
        'original_price': 72000,
        'currency': 'IDR',
        'category_key': 'sembako',
        'category': 'Sembako',
        'quantity_text': ['5 kg', '1 karung'],
        'image_url': 'https://example.com/beras.jpg',
      });

      expect(product.id, 'prod-1');
      expect(product.sku, '00123');
      expect(product.name, 'Beras Pulen 5kg');
      expect(product.price, 68000);
      expect(product.originalPrice, 72000);
      expect(product.currency, 'IDR');
      expect(product.categoryKey, 'sembako');
      expect(product.category, 'Sembako');
      expect(product.quantityText, ['5 kg', '1 karung']);
      expect(product.primaryQuantityText, '5 kg');
      expect(product.imageUrl, 'https://example.com/beras.jpg');
    });

    test('handles nullable optional fields and defaults cleanly', () {
      final product = CatalogProduct.fromJson({
        'id': 'prod-2',
        'name': 'Gula Pasir',
        'price': 16000,
        'original_price': null,
        'category': null,
        'image_url': null,
        'category_key': null,
      });

      expect(product.id, 'prod-2');
      expect(product.sku, '');
      expect(product.name, 'Gula Pasir');
      expect(product.price, 16000);
      expect(product.originalPrice, isNull);
      expect(product.currency, 'IDR');
      expect(product.categoryKey, isNull);
      expect(product.category, isNull);
      expect(product.quantityText, isEmpty);
      expect(product.primaryQuantityText, isNull);
      expect(product.imageUrl, isNull);
    });

    test('throws FormatException on missing or empty id', () {
      expect(
        () => CatalogProduct.fromJson({'name': 'Teh Botol', 'price': 5000}),
        throwsFormatException,
      );
      expect(
        () => CatalogProduct.fromJson({
          'id': '   ',
          'name': 'Teh Botol',
          'price': 5000,
        }),
        throwsFormatException,
      );
    });

    test('throws FormatException on missing or empty name', () {
      expect(
        () => CatalogProduct.fromJson({'id': 'p1', 'price': 5000}),
        throwsFormatException,
      );
      expect(
        () => CatalogProduct.fromJson({
          'id': 'p1',
          'name': '',
          'price': 5000,
        }),
        throwsFormatException,
      );
    });

    test('throws FormatException on invalid price or non-string sku', () {
      expect(
        () => CatalogProduct.fromJson({'id': 'p1', 'name': 'Kopi'}),
        throwsFormatException,
      );
      expect(
        () => CatalogProduct.fromJson({
          'id': 'p1',
          'name': 'Kopi',
          'price': -100,
        }),
        throwsFormatException,
      );
      expect(
        () => CatalogProduct.fromJson({
          'id': 'p1',
          'name': 'Kopi',
          'price': '5000',
        }),
        throwsFormatException,
      );
      expect(
        () => CatalogProduct.fromJson({
          'id': 'p1',
          'name': 'Kopi',
          'price': 5000.5,
        }),
        throwsFormatException,
      );
      expect(
        () => CatalogProduct.fromJson({
          'id': 'p1',
          'sku': 123,
          'name': 'Kopi',
          'price': 5000,
        }),
        throwsFormatException,
      );
    });
  });

  group('CatalogPage.fromJson', () {
    test('parses pagination metadata and product list', () {
      final page = CatalogPage.fromJson({
        'page': 1,
        'limit': 20,
        'total': 45,
        'total_pages': 3,
        'next_page': 2,
        'products': [
          {
            'id': 'p1',
            'sku': '00007',
            'name': 'Minyak Goreng 1L',
            'price': 18500,
          },
          {
            'id': 'p2',
            'sku': '00008',
            'name': 'Sabun Mandi',
            'price': 4500,
          },
        ],
      });

      expect(page.page, 1);
      expect(page.limit, 20);
      expect(page.total, 45);
      expect(page.totalPages, 3);
      expect(page.nextPage, 2);
      expect(page.products, hasLength(2));
      expect(page.products.first.sku, '00007');
      expect(page.products.last.name, 'Sabun Mandi');
    });

    test('throws FormatException when products field is missing or invalid', () {
      expect(
        () => CatalogPage.fromJson({'page': 1, 'limit': 20}),
        throwsFormatException,
      );
      expect(
        () => CatalogPage.fromJson({'products': 'not-a-list'}),
        throwsFormatException,
      );
    });
  });

  group('Currency formatting and parsing', () {
    test('formatRupiah formats positive, zero, and negative amounts', () {
      expect(formatRupiah(50000), 'Rp50.000');
      expect(formatRupiah(12500), 'Rp12.500');
      expect(formatRupiah(1000000), 'Rp1.000.000');
      expect(formatRupiah(0), 'Rp0');
      expect(formatRupiah(-500), '-Rp500');
    });

    test('parseRupiah accepts valid plain digits and Rp-prefixed inputs', () {
      expect(parseRupiah('50000'), 50000);
      expect(parseRupiah('Rp 12000'), 12000);
      expect(parseRupiah('rp12000'), 12000);
      expect(parseRupiah('0'), 0);
      expect(parseRupiah('$maxRupiahAmount'), maxRupiahAmount);
    });

    test('parseRupiah rejects decimals, negatives, text, empty, and overflow', () {
      expect(parseRupiah('12.5'), isNull);
      expect(parseRupiah('-100'), isNull);
      expect(parseRupiah('abc'), isNull);
      expect(parseRupiah(''), isNull);
      expect(parseRupiah('   '), isNull);
      expect(parseRupiah('Rp'), isNull);
      expect(parseRupiah('${maxRupiahAmount + 1}'), isNull);
    });
  });
}
