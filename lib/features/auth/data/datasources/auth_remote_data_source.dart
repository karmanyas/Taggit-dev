import 'package:dio/dio.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/network/api_endpoints.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/network/interceptors/auth_interceptor.dart';
import 'package:taggit/features/auth/data/models/auth_dtos.dart';

/// Talks to the auth endpoints of `docs/api/openapi.yaml`. May throw; the
/// repository maps errors.
abstract interface class AuthRemoteDataSource {
  Future<void> requestOtp({required String email});
  Future<AuthSessionDto> verifyOtp({
    required String email,
    required String code,
  });
  Future<UserDto> fetchCurrentUser();

  /// Revokes [refreshToken] on the server.
  Future<void> signOut({String? refreshToken});
}

class HttpAuthRemoteDataSource implements AuthRemoteDataSource {
  HttpAuthRemoteDataSource(this._dio);

  final Dio _dio;

  static final _public = Options(extra: {AuthInterceptor.skipAuth: true});

  @override
  Future<void> requestOtp({required String email}) async {
    await _dio.post<void>(
      ApiEndpoints.otpRequest,
      data: {'email': email},
      options: _public,
    );
  }

  @override
  Future<AuthSessionDto> verifyOtp({
    required String email,
    required String code,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.otpVerify,
      data: {'email': email, 'code': code},
      options: _public,
    );
    return AuthSessionDto.fromJson(response.data!);
  }

  @override
  Future<UserDto> fetchCurrentUser() async {
    final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.me);
    return UserDto.fromJson(response.data!);
  }

  @override
  Future<void> signOut({String? refreshToken}) async {
    await _dio.post<void>(
      ApiEndpoints.logout,
      data: {'refreshToken': ?refreshToken},
    );
  }
}

/// In-app fake used while `USE_MOCK_API=true` (default in dev) so UI work is
/// not blocked on the backend.
///
/// Any email "receives" a code; any 6-digit code verifies except `000000`,
/// which fails the way the real API does (400 `invalid_code`).
class FakeAuthRemoteDataSource implements AuthRemoteDataSource {
  FakeAuthRemoteDataSource({this.latency = const Duration(milliseconds: 700)});

  static const rejectedCode = '000000';

  final Duration latency;
  UserDto? _current;

  @override
  Future<void> requestOtp({required String email}) =>
      Future<void>.delayed(latency);

  @override
  Future<AuthSessionDto> verifyOtp({
    required String email,
    required String code,
  }) async {
    await Future<void>.delayed(latency);
    if (code.length != 6 || code == rejectedCode) {
      throw const ValidationFailure(
        message: 'That code is incorrect. Check your email and try again.',
        code: ApiErrorCodes.invalidCode,
      );
    }
    // No display name, like a fresh account on the real API.
    final user = UserDto(
      id: 'usr_${email.toLowerCase().hashCode.abs()}',
      email: email,
    );
    _current = user;
    return AuthSessionDto(
      accessToken: 'fake-access-${DateTime.now().millisecondsSinceEpoch}',
      refreshToken: 'fake-refresh',
      user: user,
    );
  }

  @override
  Future<UserDto> fetchCurrentUser() async {
    await Future<void>.delayed(latency);
    final user = _current;
    if (user == null) throw const UnauthorizedFailure();
    return user;
  }

  @override
  Future<void> signOut({String? refreshToken}) async {
    await Future<void>.delayed(latency ~/ 3);
    _current = null;
  }
}
