import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'config/app_config.dart';
import 'models/catalog_product.dart';
import 'services/catalog_api_service.dart';
import 'utils/currency_formatter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KasirDigitalM2App());
}

/// Minimal Week-1 M2 entry point while full UI screens are designed in Figma.
class KasirDigitalM2App extends StatelessWidget {
  const KasirDigitalM2App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kasir Digital 3006',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'PlusJakartaSans',
        colorSchemeSeed: const Color(0xFF0F766E),
      ),
      home: const _M2FoundationPage(),
    );
  }
}

class _M2FoundationPage extends StatefulWidget {
  const _M2FoundationPage();

  @override
  State<_M2FoundationPage> createState() => _M2FoundationPageState();
}

class _M2FoundationPageState extends State<_M2FoundationPage> {
  late final http.Client _httpClient;
  late final HttpCatalogApiService _catalogApi;

  bool _isLoading = false;
  String? _error;
  CatalogPage? _page;

  @override
  void initState() {
    super.initState();
    _httpClient = http.Client();
    _catalogApi = HttpCatalogApiService(
      client: _httpClient,
      baseUrl: AppConfig.apiBaseUrl,
    );
  }

  @override
  void dispose() {
    _httpClient.close();
    super.dispose();
  }

  Future<void> _testApiConnection() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await _catalogApi.fetchPage(1);
      if (!mounted) return;
      setState(() {
        _page = result;
        _isLoading = false;
      });
    } on CatalogApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat katalog dari API.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Kasir Digital 3006 — M2 Core')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        width: 56,
                        height: 56,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kasir Digital 3006',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tahap M2: Fondasi, Model, REST API & SQLite siap. UI penuh dirancang di Figma.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Endpoint API: ${AppConfig.apiBaseUrl}/pages/1.json',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _isLoading ? null : _testApiConnection,
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text(_isLoading ? 'Memuat...' : 'Uji Koneksi Katalog API'),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ),
            if (_page != null) ...[
              Text(
                'Total produk katalog: ${_page!.total} (halaman 1 dari ${_page!.totalPages})',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: _page!.products.length,
                  itemBuilder: (context, index) {
                    final item = _page!.products[index];
                    return ListTile(
                      dense: true,
                      title: Text(item.name),
                      subtitle: Text('SKU ${item.sku}'),
                      trailing: Text(formatRupiah(item.price)),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
