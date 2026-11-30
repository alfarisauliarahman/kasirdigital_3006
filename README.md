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

Data katalog referensi produk ritel Indonesia (27.107 produk, 84 kategori berlabel) disajikan melalui endpoint statis berpaginasi di GitHub Pages (HTTP `GET`, format `JSON`, tanpa API key):

- **Repo API:** https://github.com/alfarisauliarahman/kasirdigital-3006-api
- **Base URL:** `https://alfarisauliarahman.github.io/kasirdigital-3006-api`
- **Halaman 1 Katalog (20 item/halaman):** https://alfarisauliarahman.github.io/kasirdigital-3006-api/pages/1.json
- **Health Check:** https://alfarisauliarahman.github.io/kasirdigital-3006-api/health.json
- **Daftar Kategori:** https://alfarisauliarahman.github.io/kasirdigital-3006-api/categories.json
- **Filter per Kategori:** `GET /by-category/{category_key}.json`
- **Indeks Pencarian Lengkap:** `GET /products.json`

## Struktur Proyek Saat Ini (Tahap M2)

```text
kasirdigital_3006/
├── assets/
│   ├── fonts/               # PlusJakartaSans (Regular, Medium, SemiBold, Bold)
│   └── images/app_logo.png  # Logo lokal aplikasi
├── lib/
│   ├── config/              # AppConfig & FirebaseConfig (--dart-define)
│   ├── models/              # CatalogProduct, StoreProduct, CartItem, SaleTransaction, UserSession
│   ├── providers/           # CatalogProvider, StoreProvider, CartProvider, HistoryProvider, SettingsProvider
│   ├── services/            # HttpCatalogApiService, SqfliteDatabaseService, SharedPreferencesStore, FirebaseAuthService
│   ├── utils/               # Formatter & parser rupiah integer
│   └── main.dart            # Layar verifikasi M2 (sebelum implementasi penuh UI hasil Figma)
└── test/
    ├── fakes/               # Fake services/repositories untuk pengujian offline
    ├── models/              # Unit test parsing JSON & parser rupiah
    ├── services/            # Unit test MockClient HTTP & penanganan error
    ├── providers/           # Unit test CartProvider & checkout
    └── database/            # Test SQLite FFI (isolasi UID, snapshot struk, batas tanggal)
```

## Roadmap Pengerjaan Bertahap

1. **Minggu 1 (M2 — Selesai pada tahap ini):** Inisialisasi W10, aset & font lokal, model `fromJson`, `HttpCatalogApiService`, skema `sqflite`, `Provider` state management, 27 unit/DB test offline, dan deployment REST API publik.
2. **Minggu 2 (Desain Figma & Implementasi UI):** Perancangan layar inti di Figma (`figma-cli`), implementasi layar Kasir, Katalog, Detail + Hero, Pembayaran, Riwayat & Struk, serta binding SQLite.
3. **Minggu 3 (Auth, Pengujian UI & Rilis):** Integrasi penuh Firebase Authentication, widget test offline, animasi/gesture polish, signing keystore sendiri, dan build APK release final.

## Menjalankan & Menguji

```sh
flutter pub get
flutter analyze
flutter test
```

### Konfigurasi API & Firebase (Tanpa Commit Key)

Endpoint API dapat dioverride dengan `--dart-define=API_BASE_URL=...`. Konfigurasi Firebase Android diinjeksi lewat `--dart-define` agar tidak ada API key yang masuk repositori Git:

```sh
flutter run \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_STORAGE_BUCKET=...
```

### Signing APK Release (W9)

Salin [`android/key.properties.example`](android/key.properties.example) menjadi `android/key.properties` dan arahkan ke file `.jks` lokal (keduanya diabaikan oleh `.gitignore`).
