import 'package:dio/dio.dart';
import 'package:taggit/core/config/app_config.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/network/interceptors/auth_interceptor.dart';
import 'package:taggit/core/network/session_events.dart';
import 'package:taggit/core/storage/secure_store.dart';

/// Builds the app's HTTP client for the API in `docs/api/openapi.yaml`.
///
/// [adapter] replaces the transport, for tests.
Dio createApiClient({
  required AppConfig config,
  required SecureStore secureStore,
  required SessionEvents sessionEvents,
  HttpClientAdapter? adapter,
}) {
  final options = BaseOptions(
    baseUrl: config.apiBaseUrl,
    connectTimeout: config.connectTimeout,
    receiveTimeout: config.receiveTimeout,
    sendTimeout: config.connectTimeout,
    headers: const {'Accept': 'application/json'},
    contentType: Headers.jsonContentType,
  );

  final dio = Dio(options);
  if (adapter != null) dio.httpClientAdapter = adapter;

  // Shares the transport (one connection pool; closing `dio` closes both).
  final refreshClient = Dio(options)..httpClientAdapter = dio.httpClientAdapter;
  dio.interceptors.add(
    AuthInterceptor(
      secureStore: secureStore,
      sessionEvents: sessionEvents,
      refreshClient: refreshClient,
    ),
  );

  if (config.enableNetworkLogs && !config.isProd) {
    dio.interceptors.add(
      LogInterceptor(
        requestBody: true,
        responseBody: true,
        logPrint: (line) => AppLogger.debug('$line', tag: 'http'),
      ),
    );
  }
  return dio;
}
