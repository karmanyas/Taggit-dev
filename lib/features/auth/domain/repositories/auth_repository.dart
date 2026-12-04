import 'package:taggit/core/error/result.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';

/// Passwordless email sign-in: request a 6-digit code, then verify it.
/// Implementations live in `data/`. Methods never throw; they return a
/// [Result].
abstract interface class AuthRepository {
  /// Restores a persisted session on app start. `Ok(null)` = no session.
  Future<Result<User?>> restoreSession();

  /// Emails a one-time 6-digit code to [email].
  Future<Result<void>> requestOtp({required String email});

  /// Exchanges the emailed [code] for a session.
  Future<Result<User>> verifyOtp({required String email, required String code});

  /// Clears the local session. When [notifyServer] is true the backend is also
  /// told to revoke the token (best effort; local data is cleared regardless).
  Future<Result<void>> signOut({bool notifyServer = true});
}
