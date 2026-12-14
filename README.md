# Kasir Digital 3006 (`kasirdigital_3006`)

Aplikasi kasir digital (Point of Sales) berbasis Flutter untuk tugas proyek akhir mata kuliah **Aplikasi Mobile (DIF61144)** dan **Praktikum Aplikasi Mobile (DIF61145)**, Departemen Informatika, Universitas Andalas.

## Identitas Proyek (W10)

| Field | Nilai |
|---|---|
| Mahasiswa | Alfaris Aulia Rahman |
| NIM | `2411533006` |
| Tema | Kasir Digital (Point of Sales) |
| Nama Proyek | `kasirdigital_3006` |
| Application ID | `dev.appmob.alfaris.kasirdigital_3006` |
| Label Aplikasi Android | `Kasir Digital 3006` |

## Live REST API (M2)

Data katalog referensi produk ritel Indonesia gabungan (27.108 produk AEON dengan harga Rupiah & 84 kategori berlabel yang diperkaya 6.955 barcode EAN-13/UPC asli dari Open Food Facts serta fallback pencarian barcode Open Food Facts v2) disajikan melalui endpoint statis berpaginasi di GitHub Pages (HTTP `GET`, format `JSON`, tanpa API key):

- **Repo API:** https://github.com/alfarisauliarahman/kasirdigital-3006-api
- **Base URL:** `https://alfarisauliarahman.github.io/kasirdigital-3006-api`
- **Halaman 1 Katalog (20 item/halaman):** https://alfarisauliarahman.github.io/kasirdigital-3006-api/pages/1.json
- **Health Check:** https://alfarisauliarahman.github.io/kasirdigital-3006-api/health.json
- **Daftar Kategori:** https://alfarisauliarahman.github.io/kasirdigital-3006-api/categories.json
- **Filter per Kategori:** `GET /by-category/{category_key}.json`
- **Indeks Pencarian Lengkap:** `GET /products.json`

## Ringkasan Fitur & Pemenuhan W1-W10

| Kriteria | Implementasi di `kasirdigital_3006` |
|---|---|
| **W1** Navigasi & Data | `SplashScreen`, `LoginScreen`, `RegisterScreen`, `MainShell`, `ProductDetailScreen`, `SettingsScreen` |
| **W2** List, Gambar & Aset | `GridView.builder` / `ListView.builder`, `ProductThumbnail` (loading/error builder), `app_logo.png`, font lokal `PlusJakartaSans` |
| **W3** State Management | `Provider` + `ChangeNotifier` (`CartProvider`, `StoreProvider`, `CatalogProvider`, `HistoryProvider`, `SettingsProvider`) dengan `watch`/`read` |
| **W4** REST API & 4 State | `HttpCatalogApiService` (HTTP GET, cek status 2xx, timeout, `CatalogApiException`), state loading, data, kosong, error + Coba Lagi |
| **W5** Storage Lokal | `SharedPreferencesStore` (tema & nama toko) + `SqfliteDatabaseService` v2 (produk toko per UID, transaksi atomik + struk, cache katalog offline) |
| **W6** Animasi & Gestur | `Hero` antarhalaman katalog-detail, `AnimatedSwitcher` pada total harga, swipe-to-delete item di halaman pembayaran |
| **W7** Autentikasi | `FirebaseAuthService` email/kata sandi (login, daftar, keluar) + `AuthGate` berbasis `authStateChanges()` |
| **W8** Testing & Linting | `flutter analyze` bersih (0 issue), unit test model/service/provider/DB FFI, widget test offline, dan `integration_test` |
| **W9** Rilis Android | APK release ditandatangani keystore lokal (`android/key.properties`), izin `INTERNET` & `CAMERA` di `AndroidManifest.xml` |
| **W10** Identitas | Nama proyek `kasirdigital_3006`, package `dev.appmob.alfaris.kasirdigital_3006`, label Android `Kasir Digital 3006` |
| **Bonus** | Debounce pencarian, paginasi API, cache SQLite offline, layout responsif tablet split-screen (`LayoutBuilder`), `integration_test` |

### Fitur Kasir POS Minimarket (POS v4)
- **Header Register Biru Ritel & Navigasi Adaptif:** Bottom navigation highlight penuh di ponsel (`< 840dp`) dan topbar terminal kasir di layar lebar/tablet (`>= 840dp`).
- **Pencarian Terpadu di Kasir:** Cari barang toko lokal sekaligus hasil katalog online (`Dari Katalog Online`) dengan tombol cepat `+ Jual` untuk langsung impor dan masuk keranjang.
- **Scan Barcode Kamera (`mobile_scanner`):** Pemindaian barcode produk langsung dari layar Kasir atau Katalog, lengkap dengan suara bip kasir native, senter, input SKU manual, normalisasi leading-zero UPC-A/EAN-13, pencarian SKU ke API, dan fallback Open Food Facts v2.
- **Tahan Transaksi & Tambah Manual:** Antrean sementara (`Tahan` / `Antrean`) serta input barang toko manual tanpa katalog.
- **Pembayaran Tunai & QRIS + Struk:** Numpad POS 4x3, pilihan cepat `Uang Pas` / `Rp50.000` / `Rp100.000`, mode QRIS, struk termal, dan tombol `Salin Struk` ke clipboard.

## Struktur Proyek

```text
kasirdigital_3006/
├── assets/
│   ├── fonts/               # PlusJakartaSans (Regular, Medium, SemiBold, Bold)
│   └── images/app_logo.png  # Logo lokal aplikasi
├── integration_test/
│   └── app_e2e_test.dart    # Integration test alur penuh di emulator Android
├── lib/
│   ├── config/              # AppConfig & FirebaseConfig (--dart-define)
│   ├── models/              # CatalogProduct, StoreProduct, CartItem, SaleTransaction, UserSession
│   ├── providers/           # CatalogProvider, StoreProvider, CartProvider, HistoryProvider, SettingsProvider
│   ├── screens/             # Auth, MainShell, Kasir, BarcodeScanner, Katalog, Detail, Checkout, Receipt, History, Settings
│   ├── services/            # HttpCatalogApiService, SqfliteDatabaseService, SharedPreferencesStore, FirebaseAuthService
│   ├── theme/               # AppTheme & palet POS v4 Light/Dark
│   ├── utils/               # Formatter rupiah integer, tanggal Indonesia, & suara bip scanner native
│   ├── widgets/             # Komponen POS v4 (BottomNav, FloatingCartDock, SearchField, ManualDialog, ResponsiveCenter)
│   ├── app.dart             # Root app & dependency injection
│   └── main.dart            # Entrypoint aplikasi & inisialisasi Firebase
└── test/
    ├── database/            # Test SQLite FFI (isolasi UID, snapshot struk, cache offline)
    ├── fakes/               # Fake services/repositories untuk pengujian offline
    ├── models/              # Unit test parsing JSON & parser rupiah
    ├── providers/           # Unit test Catalog, Store, Cart, History, Settings
    ├── services/            # Unit test MockClient HTTP & penanganan error W4
    └── widgets/             # Widget test alur auth, katalog 4 state, POS v4, tablet LayoutBuilder
```

## Menjalankan & Menguji

```sh
flutter pub get
flutter analyze
flutter test
```

Menjalankan integration test pada emulator atau perangkat Android yang terhubung:

```sh
flutter test integration_test/app_e2e_test.dart -d <device_id>
```

### Konfigurasi API & Firebase (Tanpa Commit Key)

Endpoint API dapat dioverride dengan `--dart-define=API_BASE_URL=...`. Konfigurasi Firebase Android diinjeksi lewat `--dart-define` atau file lokal `firebase.env` (diabaikan oleh `.gitignore`) agar tidak ada API key yang masuk repositori Git:

```sh
flutter run \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...
```

### Build APK Release (W9)

1. Salin [`android/key.properties.example`](android/key.properties.example) menjadi `android/key.properties` dan arahkan ke file `.jks` lokal (keduanya diabaikan oleh `.gitignore`).
2. Pastikan `android/app/google-services.json` atau file `firebase.env` lokal tersedia sesuai proyek Firebase Anda.
3. Jalankan build release:

```sh
flutter build apk --release --dart-define-from-file=firebase.env
```
