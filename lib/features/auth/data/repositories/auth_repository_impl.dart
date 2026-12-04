import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/features/auth/data/datasources/auth_local_data_source.dart';
import 'package:taggit/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:taggit/features/auth/data/models/auth_dtos.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';
import 'package:taggit/features/auth/domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl({required this._remote, required this._local});

  final AuthRemoteDataSource _remote;
  final AuthLocalDataSource _local;

  @override
  Future<Result<User?>> restoreSession() => runGuarded(() async {
    final token = await _local.readAccessToken();
    if (token == null) return null;
    // Offline-first: trust the cached user so the app opens instantly
    // without network. A 401 on the first real API call will end the
    // session via SessionEvents.
    final cached = await _local.readCachedUser();
    return cached?.toDomain();
  });

  @override
  Future<Result<void>> requestOtp({required String email}) =>
      runGuarded(() => _remote.requestOtp(email: email.trim().toLowerCase()));

  @override
  Future<Result<User>> verifyOtp({
    required String email,
    required String code,
  }) => runGuarded(() async {
    final session = await _remote.verifyOtp(
      email: email.trim().toLowerCase(),
      code: code.trim(),
    );
    await _local.saveSession(session);
    return session.user.toDomain();
  });

  @override
  Future<Result<void>> signOut({bool notifyServer = true}) => runGuarded(
    () async {
      try {
        if (notifyServer) {
          await _remote.signOut(refreshToken: await _local.readRefreshToken());
        }
      } on Object catch (e) {
        // Best effort: never block a local sign-out on the network.
        AppLogger.warning('Remote sign-out failed', tag: 'auth', error: e);
      } finally {
        await _local.clear();
      }
    },
  );
}
