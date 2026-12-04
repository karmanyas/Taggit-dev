import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/storage/secure_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:taggit/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:taggit/features/auth/data/repositories/auth_repository_impl.dart';

void main() {
  late InMemorySecureStore store;
  late AuthRepositoryImpl repository;

  setUp(() {
    store = InMemorySecureStore();
    repository = AuthRepositoryImpl(
      remote: FakeAuthRemoteDataSource(latency: Duration.zero),
      local: AuthLocalDataSource(store),
    );
  });

  test('restoreSession returns null when nothing is stored', () async {
    final result = await repository.restoreSession();
    expect(result.isOk, isTrue);
    expect(result.valueOrNull, isNull);
  });

  test('requestOtp succeeds', () async {
    expect(
      (await repository.requestOtp(email: 'jane@taggit.dev')).isOk,
      isTrue,
    );
  });

  test(
    'verifyOtp persists the session; restoreSession returns the user',
    () async {
      final result = await repository.verifyOtp(
        email: ' Jane@Taggit.dev ',
        code: '123456',
      );

      expect(result.valueOrNull?.email, 'jane@taggit.dev');
      expect(await store.read(SecureKeys.accessToken), isNotNull);
      expect(
        (await repository.restoreSession()).valueOrNull?.displayName,
        'Jane',
      );
    },
  );

  test('a wrong code fails with invalid_code and stores nothing', () async {
    final result = await repository.verifyOtp(
      email: 'jane@taggit.dev',
      code: FakeAuthRemoteDataSource.rejectedCode,
    );

    expect(result.failureOrNull, isA<ValidationFailure>());
    expect(result.failureOrNull?.code, ApiErrorCodes.invalidCode);
    expect(await store.read(SecureKeys.accessToken), isNull);
  });

  test('signOut clears every persisted auth key', () async {
    await repository.verifyOtp(email: 'jane@taggit.dev', code: '123456');

    final result = await repository.signOut();

    expect(result.isOk, isTrue);
    expect(await store.read(SecureKeys.accessToken), isNull);
    expect(await store.read(SecureKeys.refreshToken), isNull);
    expect(await store.read(SecureKeys.cachedUser), isNull);
  });
}
