import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/network/network_providers.dart';
import 'package:taggit/features/auth/auth_providers.dart';
import 'package:taggit/features/auth/domain/entities/auth_state.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';
import 'package:taggit/features/auth/domain/repositories/auth_repository.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

const _user = User(id: 'u1', email: 'jane@taggit.dev', displayName: 'Jane');

void main() {
  late _MockAuthRepository repository;

  setUp(() {
    repository = _MockAuthRepository();
    when(() => repository.signOut(notifyServer: any(named: 'notifyServer')))
        .thenAnswer((_) async => const Ok(null));
  });

  /// Starts the controller with [restored] as the persisted session.
  /// Must be called after stubbing, because `build()` runs immediately.
  Future<ProviderContainer> start({User? restored}) async {
    when(() => repository.restoreSession())
        .thenAnswer((_) async => Ok(restored));
    final container = ProviderContainer(
      overrides: [authRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    // Keep the controller alive for the whole test.
    container.listen(authControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    return container;
  }

  void stubVerify(Result<User> result) {
    when(
      () => repository.verifyOtp(
        email: any(named: 'email'),
        code: any(named: 'code'),
      ),
    ).thenAnswer((_) async => result);
  }

  test('starts Unauthenticated when no session is stored', () async {
    final container = await start();

    expect(
      container.read(authControllerProvider).value,
      const Unauthenticated(),
    );
  });

  test('restores an existing session', () async {
    final container = await start(restored: _user);

    expect(
      container.read(authControllerProvider).value,
      const Authenticated(_user),
    );
    expect(container.read(currentUserProvider), _user);
  });

  test('requestOtp delegates and does not change the session', () async {
    when(() => repository.requestOtp(email: any(named: 'email')))
        .thenAnswer((_) async => const Ok(null));
    final container = await start();

    final result = await container
        .read(authControllerProvider.notifier)
        .requestOtp(_user.email);

    expect(result.isOk, isTrue);
    verify(() => repository.requestOtp(email: _user.email)).called(1);
    expect(
      container.read(authControllerProvider).value,
      const Unauthenticated(),
    );
  });

  test('verifyOtp success moves to Authenticated', () async {
    stubVerify(const Ok(_user));
    final container = await start();

    final result = await container
        .read(authControllerProvider.notifier)
        .verifyOtp(email: _user.email, code: '123456');

    expect(result.isOk, isTrue);
    expect(
      container.read(authControllerProvider).value,
      const Authenticated(_user),
    );
  });

  test('verifyOtp failure keeps the user signed out and returns it', () async {
    stubVerify(const Err(UnauthorizedFailure()));
    final container = await start();

    final result = await container
        .read(authControllerProvider.notifier)
        .verifyOtp(email: _user.email, code: '000000');

    expect(result.failureOrNull, isA<UnauthorizedFailure>());
    expect(
      container.read(authControllerProvider).value,
      const Unauthenticated(),
    );
  });

  test('signOut clears the session', () async {
    final container = await start(restored: _user);

    await container.read(authControllerProvider.notifier).signOut();

    expect(
      container.read(authControllerProvider).value,
      const Unauthenticated(),
    );
    verify(() => repository.signOut()).called(1);
  });

  test('session-expired event signs out locally, not on the server', () async {
    final container = await start(restored: _user);

    container.read(sessionEventsProvider).notifySessionExpired();
    await pumpEventQueue();

    expect(
      container.read(authControllerProvider).value,
      const Unauthenticated(sessionExpired: true),
    );
    verify(() => repository.signOut(notifyServer: false)).called(1);
  });
}
