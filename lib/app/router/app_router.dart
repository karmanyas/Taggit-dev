import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/app/router/app_routes.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/features/auth/domain/entities/auth_state.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/auth/presentation/pages/login_page.dart';
import 'package:taggit/features/devices/presentation/pages/add_taggit_page.dart';
import 'package:taggit/features/devices/presentation/pages/my_taggits_page.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';
import 'package:taggit/features/permissions/presentation/pages/permissions_page.dart';
import 'package:taggit/features/settings/presentation/pages/settings_page.dart';
import 'package:taggit/features/splash/presentation/splash_page.dart';

/// Inputs of the route guard.
typedef _GuardInputs = ({AsyncValue<AuthState> auth, bool onboarded});

/// The app router. Re-evaluates redirects whenever the session or the
/// permissions onboarding state changes, so the flow
/// login -> permissions -> My TAGGITs is fully declarative.
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final inputs = ValueNotifier<_GuardInputs>((
    auth: const AsyncLoading(),
    onboarded: ref.read(permissionsOnboardingProvider),
  ));
  ref
    ..listen<AsyncValue<AuthState>>(
      authControllerProvider,
      (_, next) =>
          inputs.value = (auth: next, onboarded: inputs.value.onboarded),
      fireImmediately: true,
    )
    ..listen<bool>(
      permissionsOnboardingProvider,
      (_, next) => inputs.value = (auth: inputs.value.auth, onboarded: next),
    );

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: !ref.read(appConfigProvider).isProd,
    refreshListenable: inputs,
    redirect: (context, state) => authGuard(
      inputs.value.auth,
      state.uri,
      permissionsOnboarded: inputs.value.onboarded,
    ),
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        builder: (context, state) => const SplashPage(),
      ),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginPage(),
      ),
      GoRoute(
        path: AppRoutes.permissions,
        builder: (context, state) => const PermissionsPage(),
      ),
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const MyTaggitsPage(),
        routes: [
          GoRoute(
            path: 'add',
            parentNavigatorKey: rootNavigatorKey,
            pageBuilder: (context, state) => const MaterialPage(
              fullscreenDialog: true,
              child: AddTaggitPage(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsPage(),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    inputs.dispose();
  });
  return router;
});

/// Pure redirect logic, kept top-level so it is unit-testable without widgets.
///
/// Flow: splash (restoring) -> login -> permissions (first run) -> home.
/// Preserves the originally requested location in `?from=` so deep links
/// survive the detour.
@visibleForTesting
String? authGuard(
  AsyncValue<AuthState> auth,
  Uri uri, {
  required bool permissionsOnboarded,
}) {
  final path = uri.path;
  final from = uri.queryParameters['from'];
  final atSplash = path == AppRoutes.splash;

  final AuthState? session = auth.hasError && !auth.hasValue
      ? const Unauthenticated()
      : auth.value;

  // Still restoring the session.
  if (session == null) {
    return atSplash ? null : _withFrom(AppRoutes.splash, uri.toString());
  }

  switch (session) {
    case Unauthenticated():
      if (path == AppRoutes.login) return null;
      return _withFrom(AppRoutes.login, atSplash ? from : uri.toString());
    case Authenticated() when !permissionsOnboarded:
      if (path == AppRoutes.permissions) return null;
      return _withFrom(
        AppRoutes.permissions,
        AppRoutes.entry.contains(path) ? from : uri.toString(),
      );
    case Authenticated():
      if (AppRoutes.entry.contains(path)) {
        return _safeFrom(from) ?? AppRoutes.home;
      }
      return null;
  }
}

String _withFrom(String path, String? from) {
  final target = _safeFrom(from);
  if (target == null || target == AppRoutes.home) return path;
  return Uri(path: path, queryParameters: {'from': target}).toString();
}

/// Only allow in-app absolute paths (no scheme/host => no open redirect) that
/// are not themselves entry routes.
String? _safeFrom(String? from) {
  if (from == null || !from.startsWith('/') || from.startsWith('//')) {
    return null;
  }
  if (AppRoutes.entry.contains(Uri.parse(from).path)) return null;
  return from;
}
