/// Domain-level failure.
///
/// Every error that crosses the data -> domain boundary is mapped into one of
/// these types (see `exception_mapper.dart`). The presentation layer only ever
/// sees a [Failure], never a `DioException`, `PlatformException`, etc.
sealed class Failure implements Exception {
  const Failure({
    required this.message,
    this.code,
    this.cause,
    this.stackTrace,
  });

  /// Human-readable, user-safe message.
  final String message;

  /// Stable machine-readable reason from the API's Problem Details `code`
  /// (e.g. `invalid_code`, `device_already_registered`), when there is one.
  /// See `docs/API.md`.
  final String? code;

  /// The original error, kept for logging / crash reporting.
  final Object? cause;
  final StackTrace? stackTrace;

  @override
  String toString() =>
      code == null ? '$runtimeType($message)' : '$runtimeType($code: $message)';
}

/// No connectivity, DNS failure, timeouts.
final class NetworkFailure extends Failure {
  const NetworkFailure({
    super.message = 'Unable to reach the server. Check your connection.',
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// The server answered with a non-success status code.
final class ServerFailure extends Failure {
  const ServerFailure({
    super.message = 'Something went wrong on our side. Please try again.',
    super.code,
    this.statusCode,
    super.cause,
    super.stackTrace,
  });

  final int? statusCode;
}

/// 401 / expired or invalid credentials.
final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure({
    super.message = 'Your session has expired. Please sign in again.',
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// Input rejected by the server (400 / 409 / 422).
final class ValidationFailure extends Failure {
  const ValidationFailure({
    super.message = 'Some of the information provided is invalid.',
    super.code,
    this.fieldErrors = const {},
    super.cause,
    super.stackTrace,
  });

  final Map<String, String> fieldErrors;
}

/// Local persistence (secure storage, preferences, database) failed.
final class StorageFailure extends Failure {
  const StorageFailure({
    super.message = 'Unable to access local storage.',
    super.code,
    super.cause,
    super.stackTrace,
  });
}

/// Anything we did not anticipate. Always logged.
final class UnexpectedFailure extends Failure {
  const UnexpectedFailure({
    super.message = 'An unexpected error occurred.',
    super.code,
    super.cause,
    super.stackTrace,
  });
}
