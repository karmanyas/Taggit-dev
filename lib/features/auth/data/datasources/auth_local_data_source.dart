import 'dart:convert';

import 'package:taggit/core/storage/secure_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/auth/data/models/auth_dtos.dart';

/// Persists the session (tokens + cached user) in encrypted storage.
class AuthLocalDataSource {
  AuthLocalDataSource(this._store);

  final SecureStore _store;

  Future<void> saveSession(AuthSessionDto session) async {
    await _store.write(SecureKeys.accessToken, session.accessToken);
    final refresh = session.refreshToken;
    if (refresh != null) {
      await _store.write(SecureKeys.refreshToken, refresh);
    } else {
      await _store.delete(SecureKeys.refreshToken);
    }
    await _store.write(
      SecureKeys.cachedUser,
      jsonEncode(session.user.toJson()),
    );
  }

  Future<String?> readAccessToken() => _store.read(SecureKeys.accessToken);

  Future<String?> readRefreshToken() => _store.read(SecureKeys.refreshToken);

  Future<UserDto?> readCachedUser() async {
    final raw = await _store.read(SecureKeys.cachedUser);
    if (raw == null) return null;
    return UserDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> clear() async {
    await _store.delete(SecureKeys.accessToken);
    await _store.delete(SecureKeys.refreshToken);
    await _store.delete(SecureKeys.cachedUser);
  }
}
