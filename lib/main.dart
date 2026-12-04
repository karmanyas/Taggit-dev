import 'package:taggit/app/bootstrap.dart';
import 'package:taggit/core/config/app_config.dart';

/// Entry point for every environment. The environment is chosen at build time:
///
///   flutter run --dart-define-from-file=config/env.dev.json
///   flutter run --dart-define-from-file=config/env.staging.json
///   flutter build appbundle --dart-define-from-file=config/env.prod.json
///
/// With no defines, the app starts in `dev` against the mock API.
Future<void> main() => bootstrap(AppConfig.fromEnvironment());
