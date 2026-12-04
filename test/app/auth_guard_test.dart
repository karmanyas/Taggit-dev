import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/app/router/app_router.dart';
import 'package:taggit/features/auth/domain/entities/auth_state.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';

const _user = User(id: 'u1', email: 'jane@taggit.dev', displayName: 'Jane');
const AsyncValue<AuthState> _loading = AsyncLoading();
const AsyncValue<AuthState> _signedOut = AsyncData(Unauthenticated());
const AsyncValue<AuthState> _signedIn = AsyncData(Authenticated(_user));

String? guard(
  AsyncValue<AuthState> auth,
  String location, {
  bool onboarded = true,
}) => authGuard(auth, Uri.parse(location), permissionsOnboarded: onboarded);

void main() {
  group('while restoring the session', () {
    test('stays on splash', () => expect(guard(_loading, '/splash'), isNull));

    test('parks a deep link on splash, remembering it', () {
      expect(guard(_loading, '/settings'), '/splash?from=%2Fsettings');
    });
  });

  group('signed out', () {
    test('splash goes to login', () {
      expect(guard(_signedOut, '/splash'), '/login');
    });

    test('protected route goes to login, remembering it', () {
      expect(guard(_signedOut, '/settings'), '/login?from=%2Fsettings');
    });

    test('a pending deep link is carried from splash to login', () {
      expect(
        guard(_signedOut, '/splash?from=%2Fsettings'),
        '/login?from=%2Fsettings',
      );
    });

    test('login stays on login', () {
      expect(guard(_signedOut, '/login'), isNull);
    });

    test('permissions screen needs a session (not remembered as a target)', () {
      expect(guard(_signedOut, '/permissions'), '/login');
    });

    test('an auth error is treated as signed out', () {
      final error = AsyncValue<AuthState>.error(
        Exception('boom'),
        StackTrace.empty,
      );
      expect(guard(error, '/home'), '/login');
    });
  });

  group('signed in, permissions not yet requested', () {
    test('login goes to permissions', () {
      expect(guard(_signedIn, '/login', onboarded: false), '/permissions');
    });

    test('permissions stays put', () {
      expect(guard(_signedIn, '/permissions', onboarded: false), isNull);
    });

    test('a deep link waits behind the permissions screen', () {
      expect(
        guard(_signedIn, '/login?from=%2Fsettings', onboarded: false),
        '/permissions?from=%2Fsettings',
      );
      expect(
        guard(_signedIn, '/settings', onboarded: false),
        '/permissions?from=%2Fsettings',
      );
    });
  });

  group('signed in and onboarded', () {
    test(
      'splash goes home',
      () => expect(guard(_signedIn, '/splash'), '/home'),
    );

    test('permissions screen moves on to home', () {
      expect(guard(_signedIn, '/permissions'), '/home');
    });

    test('returns to the remembered location', () {
      expect(guard(_signedIn, '/permissions?from=%2Fsettings'), '/settings');
      expect(guard(_signedIn, '/login?from=%2Fsettings'), '/settings');
    });

    test('app routes are allowed', () {
      expect(guard(_signedIn, '/home'), isNull);
      expect(guard(_signedIn, '/home/add'), isNull);
      expect(guard(_signedIn, '/settings'), isNull);
    });

    test('rejects open-redirect targets', () {
      expect(guard(_signedIn, '/login?from=%2F%2Fevil.example'), '/home');
      expect(
        guard(_signedIn, '/login?from=https%3A%2F%2Fevil.example'),
        '/home',
      );
    });
  });
}
