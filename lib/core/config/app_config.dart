/// Build environments. Selected at compile time via
/// `--dart-define-from-file=config/env.<env>.json`.
enum AppEnvironment {
  dev,
  staging,
  prod;

  static AppEnvironment fromName(String name) => AppEnvironment.values
      .firstWhere((e) => e.name == name, orElse: () => AppEnvironment.dev);
}

/// Immutable, compile-time application configuration.
///
/// Values come from `--dart-define` / `--dart-define-from-file`. Defaults make
/// a plain `flutter run` (no arguments) boot the dev environment against the
/// mock API, so a fresh checkout runs with zero setup.
///
/// NEVER put secrets here: dart-defines are compiled into the binary and are
/// trivially extractable.
class AppConfig {
  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.useMockApi,
    required this.enableNetworkLogs,
    this.useSimulatedBle = false,
    this.privacyPolicyUrl = 'https://taggit.invalid/privacy',
    this.connectTimeout = const Duration(seconds: 15),
    this.receiveTimeout = const Duration(seconds: 30),
  });

  factory AppConfig.fromEnvironment() {
    const env = String.fromEnvironment('APP_ENV', defaultValue: 'dev');
    const baseUrl = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://api.dev.taggit.invalid/v1',
    );
    const useMock = bool.fromEnvironment('USE_MOCK_API', defaultValue: true);
    const netLogs = bool.fromEnvironment(
      'ENABLE_NETWORK_LOGS',
      defaultValue: true,
    );
    const simulatedBle = bool.fromEnvironment('USE_SIMULATED_BLE');
    const privacyUrl = String.fromEnvironment(
      'PRIVACY_POLICY_URL',
      defaultValue: 'https://taggit.invalid/privacy',
    );

    return AppConfig(
      environment: AppEnvironment.fromName(env),
      apiBaseUrl: baseUrl,
      useMockApi: useMock,
      enableNetworkLogs: netLogs,
      useSimulatedBle: simulatedBle,
      privacyPolicyUrl: privacyUrl,
    );
  }

  final AppEnvironment environment;
  final String apiBaseUrl;

  /// When true, data sources are backed by in-app fakes instead of HTTP.
  /// Lets UI work proceed before the backend exists.
  final bool useMockApi;
  final bool enableNetworkLogs;

  /// When true, Bluetooth sightings are simulated. For emulators (which have
  /// no Bluetooth radio) and UI demos only.
  final bool useSimulatedBle;
  final String privacyPolicyUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  bool get isProd => environment == AppEnvironment.prod;
}
