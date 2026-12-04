import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/network/network_providers.dart';
import 'package:taggit/features/auth/auth_providers.dart';
import 'package:taggit/features/auth/domain/entities/auth_state.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';

/// App-wide session state. The router listens to this to guard routes, so
/// screens never navigate on sign-in/sign-out themselves.
///
/// - `AsyncLoading`  -> restoring session (splash)
/// - `AsyncData(Authenticated)`  -> signed in
/// - `AsyncData(Unauthenticated)` -> signed out
class AuthController extends AsyncNotifier<AuthState> {
  @override
  Future<AuthState> build() async {
    final sub = ref
        .watch(sessionEventsProvider)
        .onSessionExpired
        .listen((_) => unawaited(_onSessionExpired()));
    ref.onDispose(sub.cancel);

    final result = await ref.watch(authRepositoryProvider).restoreSession();
    return switch (result) {
      Ok(value: final user?) => Authenticated(user),
      _ => const Unauthenticated(),
    };
  }

  /// Step 1 of sign-in: email a one-time code. Returns the [Result] so the
  /// login screen can show a failure.
  Future<Result<void>> requestOtp(String email) =>
      ref.read(authRepositoryProvider).requestOtp(email: email);

  /// Step 2 of sign-in. On success the router redirects automatically.
  Future<Result<User>> verifyOtp({
    required String email,
    required String code,
  }) async {
    final result = await ref
        .read(authRepositoryProvider)
        .verifyOtp(email: email, code: code);
    if (result case Ok(:final value)) {
      state = AsyncData(Authenticated(value));
    }
    return result;
  }

  Future<void> signOut() async {
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(Unauthenticated());
  }

  Future<void> _onSessionExpired() async {
    if (state.value is! Authenticated) return;
    AppLogger.info('Session expired, signing out', tag: 'auth');
    await ref.read(authRepositoryProvider).signOut(notifyServer: false);
    state = const AsyncData(Unauthenticated(sessionExpired: true));
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

/// Convenience accessor for the signed-in user (null when signed out).
final currentUserProvider = Provider<User?>((ref) {
  final session = ref.watch(authControllerProvider).value;
  return session is Authenticated ? session.user : null;
});
