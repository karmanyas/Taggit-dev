/// Every route path in one place. Navigate with `context.go(AppRoutes.x)` /
/// `context.push(AppRoutes.x)`; never hard-code path strings in widgets.
abstract final class AppRoutes {
  static const splash = '/splash';
  static const login = '/login';
  static const permissions = '/permissions';
  static const home = '/home';
  static const addTaggit = '/home/add';
  static const settings = '/settings';

  /// Routes reachable without a session.
  static const public = {splash, login};

  /// Routes the guard redirects away from once the user is fully set up.
  static const entry = {splash, login, permissions};
}
