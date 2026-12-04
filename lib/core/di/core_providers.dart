import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/config/app_config.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/core/storage/secure_store.dart';

/// Root dependencies.
///
/// Providers that need async initialisation (config, preferences) are declared
/// here as "must override" and supplied in `bootstrap.dart`. This keeps every
/// consumer synchronous and makes tests trivial: override with fakes.

final appConfigProvider = Provider<AppConfig>(
  (ref) => throw UnimplementedError(
    'appConfigProvider must be overridden in bootstrap',
  ),
);

final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => throw UnimplementedError(
    'keyValueStoreProvider must be overridden in bootstrap',
  ),
);

final secureStoreProvider = Provider<SecureStore>(
  (ref) => FlutterSecureStore(),
);
