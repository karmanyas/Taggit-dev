import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/network/api_endpoints.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/storage/secure_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:taggit/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:taggit/features/auth/data/repositories/auth_repository_impl.dart';

import '../../helpers/fake_http.dart';

void main() {
  late FakeApi api;
  late InMemorySecureStore store;
  late AuthRepositoryImpl repository;

  setUp(() {
    api = FakeApi();
    store = InMemorySecureStore();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
      ..httpClientAdapter = api;
    repository = AuthRepositoryImpl(
      remote: HttpAuthRemoteDataSource(dio),
      local: AuthLocalDataSource(store),
    );
  });

  test('requestOtp posts the normalised email', () async {
    api.on(
      'POST',
      ApiEndpoints.otpRequest,
      (_) => const FakeReply(202, {'resendAfterSeconds': 60}),
    );

    final result = await repository.requestOtp(email: ' Jane@Example.com ');

    expect(result.isOk, isTrue);
    expect(api.requests.single.data, {'email': 'jane@example.com'});
  });

  test('verifyOtp stores the session; a missing name falls back', () async {
    api.on(
      'POST',
      ApiEndpoints.otpVerify,
      (_) => const FakeReply(200, {
        'accessToken': 'access-1',
        'refreshToken': 'refresh-1',
        'expiresIn': 900,
        'user': {'id': 'usr_1', 'email': 'jane@example.com'},
      }),
    );

    final result = await repository.verifyOtp(
      email: 'jane@example.com',
      code: '482913',
    );

    expect(api.requests.single.data, {
      'email': 'jane@example.com',
      'code': '482913',
    });
    expect(result.valueOrNull?.displayName, 'Jane');
    expect(await store.read(SecureKeys.accessToken), 'access-1');
    expect(await store.read(SecureKeys.refreshToken), 'refresh-1');
  });

  test('a wrong code surfaces the API error code', () async {
    api.on(
      'POST',
      ApiEndpoints.otpVerify,
      (_) => FakeReply.problem(
        400,
        ApiErrorCodes.invalidCode,
        detail: 'Wrong code.',
      ),
    );

    final result = await repository.verifyOtp(
      email: 'jane@example.com',
      code: '000000',
    );

    expect(result.failureOrNull?.code, ApiErrorCodes.invalidCode);
    expect(await store.read(SecureKeys.accessToken), isNull);
  });

  test('signOut revokes the refresh token, then clears it', () async {
    await store.write(SecureKeys.accessToken, 'access-1');
    await store.write(SecureKeys.refreshToken, 'refresh-1');
    api.on('POST', ApiEndpoints.logout, (_) => const FakeReply(204));

    await repository.signOut();

    expect(api.requests.single.data, {'refreshToken': 'refresh-1'});
    expect(await store.read(SecureKeys.refreshToken), isNull);
  });

  test('signOut still clears tokens when the server is unreachable', () async {
    await store.write(SecureKeys.accessToken, 'access-1');
    api.on('POST', ApiEndpoints.logout, offline);

    expect((await repository.signOut()).isOk, isTrue);
    expect(await store.read(SecureKeys.accessToken), isNull);
  });
}
