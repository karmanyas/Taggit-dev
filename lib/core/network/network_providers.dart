import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/network/api_client.dart';
import 'package:taggit/core/network/session_events.dart';

final sessionEventsProvider = Provider<SessionEvents>((ref) {
  final events = SessionEvents();
  ref.onDispose(events.dispose);
  return events;
});

/// The single configured HTTP client. Feature data sources depend on this.
final dioProvider = Provider<Dio>((ref) {
  final dio = createApiClient(
    config: ref.watch(appConfigProvider),
    secureStore: ref.watch(secureStoreProvider),
    sessionEvents: ref.watch(sessionEventsProvider),
  );
  ref.onDispose(dio.close);
  return dio;
});
