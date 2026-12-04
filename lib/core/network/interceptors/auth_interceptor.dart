import 'package:dio/dio.dart';
import 'package:taggit/core/network/api_endpoints.dart';
import 'package:taggit/core/network/session_events.dart';
import 'package:taggit/core/storage/secure_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';

/// Attaches the access token to outgoing requests. On a 401 it refreshes the
/// token once (`POST /auth/token/refresh`, which rotates the refresh token)
/// and replays the request.
///
/// - Queued: while one refresh is in flight, other failed requests wait and
///   are replayed with the new token instead of refreshing again (the server
///   treats a reused refresh token as theft).
/// - The session ends ([SessionEvents.notifySessionExpired]) only when the
///   server rejects the refresh. If the server can't be reached, the original
///   error is passed on and the user stays signed in.
///
/// Requests can opt out with `Options(extra: {AuthInterceptor.skipAuth: true})`
/// (the sign-in calls).
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this._secureStore,
    required this._sessionEvents,
    required this._refreshClient,
  });

  static const skipAuth = 'skipAuth';
  static const _tokenUsed = 'auth.tokenUsed';
  static const _replayed = 'auth.replayed';

  final SecureStore _secureStore;
  final SessionEvents _sessionEvents;

  /// Same base URL, no interceptors: used for the refresh call and replays,
  /// so neither can loop back into this interceptor.
  final Dio _refreshClient;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.extra[skipAuth] != true) {
      final token = await _secureStore.read(SecureKeys.accessToken);
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
        options.extra[_tokenUsed] = token;
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    if (err.response?.statusCode != 401 || request.extra[skipAuth] == true) {
      return handler.next(err);
    }

    switch (await _freshAccessToken(request.extra[_tokenUsed] as String?)) {
      case _Fresh(:final token):
        await _replay(request, token, handler);
      case _Rejected():
        _sessionEvents.notifySessionExpired();
        handler.next(err);
      case _Unavailable():
        handler.next(err);
    }
  }

  Future<_Outcome> _freshAccessToken(String? usedToken) async {
    final current = await _secureStore.read(SecureKeys.accessToken);
    if (current == null || current.isEmpty) return const _Rejected();
    // Another request refreshed while this one waited in the queue.
    if (current != usedToken) return _Fresh(current);

    final refreshToken = await _secureStore.read(SecureKeys.refreshToken);
    if (refreshToken == null || refreshToken.isEmpty) return const _Rejected();

    final Response<Map<String, dynamic>> response;
    try {
      response = await _refreshClient.post<Map<String, dynamic>>(
        ApiEndpoints.tokenRefresh,
        data: {'refreshToken': refreshToken},
      );
    } on DioException catch (e) {
      return switch (e.response?.statusCode) {
        400 || 401 || 403 => const _Rejected(),
        _ => const _Unavailable(), // offline, timeout, 5xx
      };
    }

    final access = response.data?['accessToken'];
    final rotated = response.data?['refreshToken'];
    if (access is! String || access.isEmpty) return const _Unavailable();

    // Signed out while the refresh was in flight: don't bring tokens back.
    if (await _secureStore.read(SecureKeys.refreshToken) != refreshToken) {
      return const _Rejected();
    }
    await _secureStore.write(SecureKeys.accessToken, access);
    if (rotated is String && rotated.isNotEmpty) {
      await _secureStore.write(SecureKeys.refreshToken, rotated);
    }
    return _Fresh(access);
  }

  Future<void> _replay(
    RequestOptions request,
    String token,
    ErrorInterceptorHandler handler,
  ) async {
    final retry = request.copyWith(
      headers: {...request.headers, 'Authorization': 'Bearer $token'},
      extra: {...request.extra, _tokenUsed: token, _replayed: true},
    );
    try {
      handler.resolve(await _refreshClient.fetch<dynamic>(retry));
    } on DioException catch (e) {
      // A brand-new token was refused: the account is gone or revoked.
      if (e.response?.statusCode == 401) _sessionEvents.notifySessionExpired();
      handler.next(e);
    }
  }
}

sealed class _Outcome {
  const _Outcome();
}

final class _Fresh extends _Outcome {
  const _Fresh(this.token);
  final String token;
}

/// The server refused the refresh (or there is nothing to refresh with).
final class _Rejected extends _Outcome {
  const _Rejected();
}

/// The refresh could not be completed right now; try again later.
final class _Unavailable extends _Outcome {
  const _Unavailable();
}
