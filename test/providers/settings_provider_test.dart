import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirdigital_3006/providers/settings_provider.dart';
import 'package:kasirdigital_3006/services/preferences_service.dart';

import '../fakes/fakes.dart';

void main() {
  test('load restores saved ThemeMode and store name', () async {
    final store = FakePreferencesStore(
      themeMode: ThemeMode.dark,
      storeName: 'Warung Maju Jaya',
    );
    final provider = SettingsProvider(store);
    addTearDown(provider.dispose);

    await provider.load();

    expect(provider.isLoaded, isTrue);
    expect(provider.themeMode, ThemeMode.dark);
    expect(provider.storeName, 'Warung Maju Jaya');
  });

  test('load and setters remain resilient when PreferencesStore throws', () async {
    final store = FakePreferencesStore()..shouldFail = true;
    final provider = SettingsProvider(store);
    addTearDown(provider.dispose);

    await provider.load();
    expect(provider.isLoaded, isTrue);
    expect(provider.themeMode, ThemeMode.system);
    expect(provider.storeName, SharedPreferencesStore.defaultStoreName);

    await provider.setThemeMode(ThemeMode.light);
    await provider.setStoreName('Toko Uji');
    expect(provider.themeMode, ThemeMode.light);
    expect(provider.storeName, 'Toko Uji');
  });

  test('setStoreName trims whitespace and falls back to default when blank', () async {
    final store = FakePreferencesStore();
    final provider = SettingsProvider(store);
    addTearDown(provider.dispose);

    await provider.setStoreName('  Toko Barokah  ');
    expect(provider.storeName, 'Toko Barokah');
    expect(store.storeName, 'Toko Barokah');

    await provider.setStoreName('   ');
    expect(provider.storeName, SharedPreferencesStore.defaultStoreName);
    expect(store.storeName, SharedPreferencesStore.defaultStoreName);

    await provider.setThemeMode(ThemeMode.dark);
    expect(store.themeMode, ThemeMode.dark);
    expect(store.saveThemeModeCalls, 1);
  });
}
