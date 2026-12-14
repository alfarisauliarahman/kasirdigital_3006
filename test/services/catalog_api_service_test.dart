import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kasirdigital_3006/services/catalog_api_service.dart';

void main() {
  late http.Client client;
  late HttpCatalogApiService service;

  tearDown(() {
    client.close();
  });

  test('fetchPage(1) sends GET to /pages/1.json and parses CatalogPage', () async {
    Uri? capturedUri;
    String? capturedMethod;
    String? acceptHeader;

    client = MockClient((request) async {
      capturedUri = request.url;
      capturedMethod = request.method;
      acceptHeader = request.headers['Accept'];
      return http.Response(
        jsonEncode({
          'page': 1,
          'limit': 20,
          'total': 1,
          'total_pages': 1,
          'next_page': null,
          'products': [
            {
              'id': 'p-1',
              'sku': '00123',
              'name': 'Kopi Kapal Api',
              'price': 3500,
              'image_url': null,
            },
          ],
        }),
        200,
      );
    });

    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/kasirdigital-3006-api/',
    );

    final page = await service.fetchPage(1);

    expect(capturedMethod, 'GET');
    expect(capturedUri?.path, '/kasirdigital-3006-api/pages/1.json');
    expect(acceptHeader, 'application/json');
    expect(page.page, 1);
    expect(page.products, hasLength(1));
    expect(page.products.first.sku, '00123');
    expect(page.products.first.name, 'Kopi Kapal Api');
  });

  test('404 with HTML body throws notFound without jsonDecode failure', () async {
    client = MockClient((request) async {
      return http.Response('<html><body><h1>404 Not Found</h1></body></html>', 404);
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    await expectLater(
      service.fetchPage(99),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.notFound)
            .having((e) => e.statusCode, 'statusCode', 404)
            .having((e) => e.retryable, 'retryable', false),
      ),
    );
  });

  test('500 throws retryable server CatalogApiException', () async {
    client = MockClient((request) async {
      return http.Response('Internal Server Error', 500);
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    await expectLater(
      service.fetchPage(1),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.server)
            .having((e) => e.statusCode, 'statusCode', 500)
            .having((e) => e.retryable, 'retryable', true),
      ),
    );
  });

  test('204 and empty body throw non-retryable invalidData', () async {
    client = MockClient((request) async {
      if (request.url.path.endsWith('1.json')) {
        return http.Response('', 204);
      }
      return http.Response('   ', 200);
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    await expectLater(
      service.fetchPage(1),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.invalidData)
            .having((e) => e.retryable, 'retryable', false),
      ),
    );

    await expectLater(
      service.fetchPage(2),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.invalidData)
            .having((e) => e.retryable, 'retryable', false),
      ),
    );
  });

  test('http.ClientException throws retryable network CatalogApiException', () async {
    client = MockClient((request) async {
      throw http.ClientException('Socket closed');
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    await expectLater(
      service.fetchPage(1),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.network)
            .having((e) => e.retryable, 'retryable', true),
      ),
    );
  });

  test('TimeoutException throws retryable timeout CatalogApiException', () async {
    client = MockClient((request) async {
      throw TimeoutException('Timed out');
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    await expectLater(
      service.fetchPage(1),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.timeout)
            .having((e) => e.retryable, 'retryable', true),
      ),
    );
  });

  test('malformed JSON throws non-retryable invalidData', () async {
    client = MockClient((request) async {
      return http.Response('{not valid json', 200);
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    await expectLater(
      service.fetchPage(1),
      throwsA(
        isA<CatalogApiException>()
            .having((e) => e.kind, 'kind', CatalogErrorKind.invalidData)
            .having((e) => e.retryable, 'retryable', false),
      ),
    );
  });

  test('searchProducts fetches /products.json once, caches, and matches name & sku', () async {
    var requestCount = 0;
    Uri? capturedUri;

    client = MockClient((request) async {
      requestCount++;
      capturedUri = request.url;
      return http.Response(
        jsonEncode({
          'products': [
            {
              'id': '1',
              'sku': '00123',
              'name': 'Indomie Goreng',
              'price': 3200,
            },
            {
              'id': '2',
              'sku': '99887',
              'name': 'Teh Pucuk Harum',
              'price': 4000,
            },
          ],
        }),
        200,
      );
    });

    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    final byName = await service.searchProducts('indomie');
    expect(capturedUri?.path, '/api/products.json');
    expect(requestCount, 1);
    expect(byName.map((p) => p.id), ['1']);

    final bySku = await service.searchProducts('00123');
    expect(requestCount, 1);
    expect(bySku.map((p) => p.id), ['1']);

    final byCaseInsensitive = await service.searchProducts('PUCUK');
    expect(requestCount, 1);
    expect(byCaseInsensitive.map((p) => p.id), ['2']);

    service.clearSearchCache();
    await service.searchProducts('teh');
    expect(requestCount, 2);
  });

  test('searchProducts normalizes leading-zero UPC-A and EAN-13 barcodes', () async {
    client = MockClient((request) async {
      return http.Response(
        jsonEncode({
          'products': [
            {
              'id': 'off-0089686010824',
              'sku': '0089686010824',
              'name': 'Indomie Mi Goreng',
              'price': 0,
            },
          ],
        }),
        200,
      );
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    final byUpc12 = await service.searchProducts('089686010824');
    expect(byUpc12.map((p) => p.id), ['off-0089686010824']);

    final byEan13 = await service.searchProducts('0089686010824');
    expect(byEan13.map((p) => p.id), ['off-0089686010824']);
  });

  test('lookupExternalBarcode uses injected client and retries 12-digit UPC with leading zero', () async {
    final requestedPaths = <String>[];
    client = MockClient((request) async {
      requestedPaths.add(request.url.path);
      if (request.url.path.endsWith('/0089686010824.json')) {
        return http.Response(
          jsonEncode({
            'status': 1,
            'product': {
              'code': '0089686010824',
              'product_name': 'Mi Goreng',
              'brands': 'Indomie',
              'quantity': '85g',
            },
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'status': 0}), 200);
    });
    service = HttpCatalogApiService(
      client: client,
      baseUrl: 'https://example.test/api',
    );

    final found = await service.lookupExternalBarcode('089686010824');
    expect(requestedPaths, [
      '/api/v2/product/089686010824.json',
      '/api/v2/product/0089686010824.json',
    ]);
    expect(found, isNotNull);
    expect(found!.name, 'Indomie Mi Goreng');
    expect(found.sku, '089686010824');
  });
}
