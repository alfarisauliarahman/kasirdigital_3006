import 'package:flutter/material.dart';

import '../services/preferences_service.dart';

/// Manages user preferences for theme mode and store display name.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(this._store);

  final PreferencesStore _store;

  ThemeMode _themeMode = ThemeMode.system;
  String _storeName = SharedPreferencesStore.defaultStoreName;
  bool _isLoaded = false;
  bool _disposed = false;

  ThemeMode get themeMode => _themeMode;
  String get storeName => _storeName;
  bool get isLoaded => _isLoaded;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Loads persisted theme mode and store name, keeping safe defaults on error.
  Future<void> load() async {
    try {
      final results = await Future.wait([
        _store.loadThemeMode(),
        _store.loadStoreName(),
      ]);
      if (_disposed) return;
      _themeMode = results[0] as ThemeMode;
      _storeName = results[1] as String;
    } catch (_) {
      // Keep default theme and store name if preferences cannot be read.
    } finally {
      if (!_disposed) {
        _isLoaded = true;
        _safeNotify();
      }
    }
  }

  /// Updates and persists the application [ThemeMode].
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _safeNotify();
    try {
      await _store.saveThemeMode(mode);
    } catch (_) {
      // Preference persistence errors do not break in-memory UI state.
    }
  }

  /// Updates and persists the store display name.
  Future<void> setStoreName(String name) async {
    final trimmed = name.trim();
    final effectiveName = trimmed.isEmpty
        ? SharedPreferencesStore.defaultStoreName
        : trimmed;
    if (_storeName == effectiveName) return;
    _storeName = effectiveName;
    _safeNotify();
    try {
      await _store.saveStoreName(effectiveName);
    } catch (_) {
      // Preference persistence errors do not break in-memory UI state.
    }
  }
}
