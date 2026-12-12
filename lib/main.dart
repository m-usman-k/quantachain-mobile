import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/logging/app_logger.dart';
import 'core/logging/file_log_sink.dart';
import 'core/theme/theme_mode_provider.dart';
import 'features/auth/presentation/auth_controller.dart';

Future<void> main() async {
  await runZonedGuarded<Future<void>>(() async {
    final binding = WidgetsFlutterBinding.ensureInitialized();
    FlutterNativeSplash.preserve(widgetsBinding: binding);

    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    log.attachSink(FileLogSink());
    log.info('QuantaChain starting');

    FlutterError.onError = (details) {
      log.error('FlutterError', details.exception, details.stack);
      FlutterError.presentError(details);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      log.error('Uncaught platform error', error, stack);
      return true;
    };
    ErrorWidget.builder = (details) => const _GenericErrorScreen();

    SharedPreferences? prefs;
    var initialTheme = ThemeMode.dark;
    late final ProviderContainer container;

    try {
      prefs = await SharedPreferences.getInstance().timeout(
        const Duration(seconds: 2),
      );
      initialTheme = loadSavedThemeMode(prefs);
    } catch (e, s) {
      log.error('Bootstrap init failed, using defaults', e, s);
    }

    container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        initialThemeModeProvider.overrideWithValue(initialTheme),
      ],
    );

    try {
      await container
          .read(authControllerProvider.notifier)
          .restoreSession()
          .timeout(const Duration(seconds: 1));
    } catch (e, s) {
      log.error('Session restore skipped', e, s);
    } finally {
      FlutterNativeSplash.remove();
    }

    final systemBrightness = PlatformDispatcher.instance.platformBrightness;
    final differsFromSystem =
        (initialTheme == ThemeMode.dark &&
            systemBrightness != Brightness.dark) ||
        (initialTheme == ThemeMode.light &&
            systemBrightness != Brightness.light);

    runApp(
      UncontrolledProviderScope(
        container: container,
        child: QuantaChainApp(fadeFromSplash: differsFromSystem),
      ),
    );
  }, (error, stack) => log.error('Uncaught zone error', error, stack));
}

class _GenericErrorScreen extends StatelessWidget {
  const _GenericErrorScreen();

  @override
  Widget build(BuildContext context) => const Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: Text('Something went wrong.')),
  );
}
