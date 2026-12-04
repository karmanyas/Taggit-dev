import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/app/app.dart';
import 'package:taggit/core/config/app_config.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/storage/key_value_store.dart';

/// Composition root: global error handling, async service initialisation and
/// dependency overrides. Everything the app needs before the first frame.
Future<void> bootstrap(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();

  // Crash reporting hook: set AppLogger.errorReporter here once a vendor
  // (Crashlytics / Sentry) is chosen.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error(
      'Flutter framework error',
      tag: 'flutter',
      error: details.exception,
      stackTrace: details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stackTrace) {
    AppLogger.error(
      'Uncaught error',
      tag: 'platform',
      error: error,
      stackTrace: stackTrace,
    );
    return true;
  };

  final keyValueStore = await SharedPrefsKeyValueStore.create();

  AppLogger.info(
    'Starting Taggit env=${config.environment.name} '
    'mockApi=${config.useMockApi} release=$kReleaseMode',
  );

  runApp(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        keyValueStoreProvider.overrideWithValue(keyValueStore),
      ],
      child: const TaggitApp(),
    ),
  );
}
