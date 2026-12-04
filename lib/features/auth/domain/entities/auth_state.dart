import 'package:taggit/features/auth/domain/entities/user.dart';

/// Session status of the app.
sealed class AuthState {
  const AuthState();
}

final class Authenticated extends AuthState {
  const Authenticated(this.user);
  final User user;

  @override
  bool operator ==(Object other) =>
      other is Authenticated && other.user == user;

  @override
  int get hashCode => user.hashCode;
}

final class Unauthenticated extends AuthState {
  const Unauthenticated({this.sessionExpired = false});

  /// True when the user was signed out because the server rejected the token,
  /// so the login screen can explain why.
  final bool sessionExpired;

  @override
  bool operator ==(Object other) =>
      other is Unauthenticated && other.sessionExpired == sessionExpired;

  @override
  int get hashCode => sessionExpired.hashCode;
}
