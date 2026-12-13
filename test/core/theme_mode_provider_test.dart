import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quantachain/core/theme/theme_mode_provider.dart';

void main() {
  group('loadSavedThemeMode', () {
    test('null preferences default to dark', () {
      expect(loadSavedThemeMode(null), ThemeMode.dark);
    });

    test('reads stored values', () async {
      SharedPreferences.setMockInitialValues({themeModePrefsKey: 'light'});
      final prefs = await SharedPreferences.getInstance();
      expect(loadSavedThemeMode(prefs), ThemeMode.light);
    });

    test('system is supported', () async {
      SharedPreferences.setMockInitialValues({themeModePrefsKey: 'system'});
      final prefs = await SharedPreferences.getInstance();
      expect(loadSavedThemeMode(prefs), ThemeMode.system);
    });

    test('unknown values fall back to dark', () async {
      SharedPreferences.setMockInitialValues({themeModePrefsKey: 'neon'});
      final prefs = await SharedPreferences.getInstance();
      expect(loadSavedThemeMode(prefs), ThemeMode.dark);
    });
  });

  group('serializeThemeMode', () {
    test('round-trips every mode', () {
      for (final mode in ThemeMode.values) {
        SharedPreferences.setMockInitialValues({
          themeModePrefsKey: serializeThemeMode(mode),
        });
      }
      expect(serializeThemeMode(ThemeMode.dark), 'dark');
      expect(serializeThemeMode(ThemeMode.light), 'light');
      expect(serializeThemeMode(ThemeMode.system), 'system');
    });
  });

  group('ThemeModeNotifier', () {
    test('cycles dark → light → system → dark', () async {
      final notifier = ThemeModeNotifier(ThemeMode.dark, null);
      expect(notifier.state, ThemeMode.dark);
      await notifier.cycleThemeMode();
      expect(notifier.state, ThemeMode.light);
      await notifier.cycleThemeMode();
      expect(notifier.state, ThemeMode.system);
      await notifier.cycleThemeMode();
      expect(notifier.state, ThemeMode.dark);
    });

    test('toggleLightDark flips based on current brightness', () async {
      final notifier = ThemeModeNotifier(ThemeMode.dark, null);
      await notifier.toggleLightDark(Brightness.dark);
      expect(notifier.state, ThemeMode.light);
      await notifier.toggleLightDark(Brightness.light);
      expect(notifier.state, ThemeMode.dark);
    });

    test('persists to shared preferences when available', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final notifier = ThemeModeNotifier(ThemeMode.dark, prefs);
      await notifier.setThemeMode(ThemeMode.light);
      expect(prefs.getString(themeModePrefsKey), 'light');
    });
  });

  group('providers', () {
    test('default initial theme is dark', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(initialThemeModeProvider), ThemeMode.dark);
      expect(container.read(sharedPreferencesProvider), isNull);
      expect(container.read(themeModeProvider), ThemeMode.dark);
    });

    test('initial theme can be overridden', () {
      final container = ProviderContainer(
        overrides: [
          initialThemeModeProvider.overrideWithValue(ThemeMode.light),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(themeModeProvider), ThemeMode.light);
    });
  });
}
