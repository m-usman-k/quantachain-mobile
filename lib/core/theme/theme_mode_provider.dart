import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String themeModePrefsKey = 'quantachain.theme_mode';

/// Parses [ThemeMode] from stored preferences synchronously before first frame.
/// Default is dark, matching the website.
ThemeMode loadSavedThemeMode(SharedPreferences? prefs) {
  final raw = prefs?.getString(themeModePrefsKey);
  return switch (raw) {
    'light' => ThemeMode.light,
    'system' => ThemeMode.system,
    _ => ThemeMode.dark,
  };
}

String serializeThemeMode(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.dark => 'dark',
    ThemeMode.light => 'light',
    ThemeMode.system => 'system',
  };
}

/// Pre-loaded initial theme mode, overridden in `ProviderScope` in `main()`.
final initialThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.dark);

/// Optional shared preferences instance injected at startup.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier(super.initial, this._prefs);

  final SharedPreferences? _prefs;

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await _prefs?.setString(themeModePrefsKey, serializeThemeMode(mode));
  }

  Future<void> toggleLightDark(Brightness currentBrightness) async {
    final next = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    await setThemeMode(next);
  }

  Future<void> cycleThemeMode() async {
    final next = switch (state) {
      ThemeMode.system => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
    };
    await setThemeMode(next);
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((
  ref,
) {
  final initial = ref.watch(initialThemeModeProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  return ThemeModeNotifier(initial, prefs);
});
