import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistence contract for lightweight app settings.
abstract class PreferencesStore {
  Future<ThemeMode> loadThemeMode();
  Future<void> saveThemeMode(ThemeMode mode);
  Future<String> loadStoreName();
  Future<void> saveStoreName(String name);
}

/// [PreferencesStore] implementation backed by [SharedPreferencesAsync].
class SharedPreferencesStore implements PreferencesStore {
  SharedPreferencesStore({SharedPreferencesAsync? prefs})
    : _prefs = prefs ?? SharedPreferencesAsync();

  static const String themeModeKey = 'theme_mode';
  static const String storeNameKey = 'store_name';
  static const String defaultStoreName = 'Kasir Digital 3006';

  final SharedPreferencesAsync _prefs;

  @override
  Future<ThemeMode> loadThemeMode() async {
    final raw = await _prefs.getString(themeModeKey);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  @override
  Future<void> saveThemeMode(ThemeMode mode) async {
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _prefs.setString(themeModeKey, value);
  }

  @override
  Future<String> loadStoreName() async {
    final raw = await _prefs.getString(storeNameKey);
    final trimmed = raw?.trim() ?? '';
    return trimmed.isEmpty ? defaultStoreName : trimmed;
  }

  @override
  Future<void> saveStoreName(String name) async {
    final trimmed = name.trim();
    await _prefs.setString(
      storeNameKey,
      trimmed.isEmpty ? defaultStoreName : trimmed,
    );
  }
}
