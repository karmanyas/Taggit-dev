import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/config/app_config.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/network/api_client.dart';
import 'package:taggit/core/network/api_endpoints.dart';
import 'package:taggit/core/network/interceptors/auth_interceptor.dart';
import 'package:taggit/core/network/session_events.dart';
import 'package:taggit/core/storage/secure_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';

import '../../helpers/fake_http.dart';

const _config = AppConfig(
  environment: AppEnvironment.dev,
  apiBaseUrl: 'https://api.test.invalid/v1',
  useMockApi: false,
  enableNetworkLogs: false,
);

void main() {
  late FakeApi api;
  late InMemorySecureStore store;
  late SessionEvents events;
  late int expiredCount;
  late Dio dio;

  setUp(() {
    api = FakeApi();
    store = InMemorySecureStore({
      SecureKeys.accessToken: 'access-1',
      SecureKeys.refreshToken: 'refresh-1',
    });
    events = SessionEvents();
    expiredCount = 0;
    events.onSessionExpired.listen((_) => expiredCount++);
    dio = createApiClient(
      config: _config,
      secureStore: store,
      sessionEvents: events,
      adapter: api,
    );
  });

  tearDown(() => events.dispose());

  /// `GET /devices` that only accepts [validToken].
  void devicesRequire(String validToken) => api.on(
    'GET',
    ApiEndpoints.devices,
    (r) => r.headers['Authorization'] == 'Bearer $validToken'
        ? const FakeReply(200, {'items': <Object>[]})
        : FakeReply.problem(401, 'unauthorized'),
  );

  Future<Result<Object?>> getDevices() => runGuarded(
    () async => (await dio.get<Object?>(ApiEndpoints.devices)).data,
  );

  test('sends the access token, but not on sign-in calls', () async {
    devicesRequire('access-1');
    api.on('POST', ApiEndpoints.otpRequest, (_) => const FakeReply(202));

    await dio.get<void>(ApiEndpoints.devices);
    await dio.post<void>(
      ApiEndpoints.otpRequest,
      data: {'email': 'jane@example.com'},
      options: Options(extra: {AuthInterceptor.skipAuth: true}),
    );

    expect(api.requests[0].headers['Authorization'], 'Bearer access-1');
    expect(api.requests[1].headers.containsKey('Authorization'), isFalse);
  });

  test('on 401 refreshes once, stores the rotated tokens, replays', () async {
    devicesRequire('access-2');
    api.on(
      'POST',
      ApiEndpoints.tokenRefresh,
      (_) => const FakeReply(200, {
        'accessToken': 'access-2',
        'refreshToken': 'refresh-2',
        'expiresIn': 900,
      }),
    );

    final result = await getDevices();

    expect(result.isOk, isTrue);
    expect(api.sentTo(ApiEndpoints.tokenRefresh).single.data, {
      'refreshToken': 'refresh-1',
    });
    expect(await store.read(SecureKeys.accessToken), 'access-2');
    expect(await store.read(SecureKeys.refreshToken), 'refresh-2');
    expect(expiredCount, 0);
  });

  test('parallel 401s share one refresh', () async {
    devicesRequire('access-2');
    api.on(
      'POST',
      ApiEndpoints.tokenRefresh,
      (_) => const FakeReply(200, {
        'accessToken': 'access-2',
        'refreshToken': 'refresh-2',
      }),
    );

    final results = await Future.wait([
      getDevices(),
      getDevices(),
      getDevices(),
    ]);

    expect(results.every((r) => r.isOk), isTrue);
    expect(api.sentTo(ApiEndpoints.tokenRefresh), hasLength(1));
  });

  test('a rejected refresh ends the session', () async {
    devicesRequire('never');
    api.on(
      'POST',
      ApiEndpoints.tokenRefresh,
      (_) => FakeReply.problem(401, 'invalid_refresh_token'),
    );

    final result = await getDevices();
    await pumpEventQueue();

    expect(result.failureOrNull, isA<UnauthorizedFailure>());
    expect(expiredCount, 1);
  });

  test('an unreachable refresh keeps the session', () async {
    devicesRequire('never');
    api.on('POST', ApiEndpoints.tokenRefresh, offline);

    final result = await getDevices();
    await pumpEventQueue();

    expect(result.failureOrNull, isA<UnauthorizedFailure>());
    expect(expiredCount, 0);
    expect(await store.read(SecureKeys.refreshToken), 'refresh-1');
  });

  test('a replay refused with the new token ends the session', () async {
    devicesRequire('never');
    api.on(
      'POST',
      ApiEndpoints.tokenRefresh,
      (_) => const FakeReply(200, {
        'accessToken': 'access-2',
        'refreshToken': 'refresh-2',
      }),
    );

    final result = await getDevices();
    await pumpEventQueue();

    expect(result.failureOrNull, isA<UnauthorizedFailure>());
    expect(expiredCount, 1);
    expect(api.sentTo(ApiEndpoints.tokenRefresh), hasLength(1));
  });

  test('without a refresh token a 401 ends the session', () async {
    await store.delete(SecureKeys.refreshToken);
    devicesRequire('never');

    await getDevices();
    await pumpEventQueue();

    expect(api.sentTo(ApiEndpoints.tokenRefresh), isEmpty);
    expect(expiredCount, 1);
  });
}
