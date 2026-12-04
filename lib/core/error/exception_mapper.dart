import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/network/api_error_codes.dart';

/// Translates any thrown error into a domain [Failure].
///
/// This is the single place that knows about transport/platform exception
/// types. Extend it when new data sources (database, BLE, NFC, ...) are added.
Failure mapExceptionToFailure(Object error, StackTrace stackTrace) {
  final failure = switch (error) {
    Failure() => error,
    DioException() => _mapDio(error, stackTrace),
    PlatformException() => StorageFailure(cause: error, stackTrace: stackTrace),
    FormatException() || TypeError() => UnexpectedFailure(
      message: 'Received data in an unexpected format.',
      cause: error,
      stackTrace: stackTrace,
    ),
    _ => UnexpectedFailure(cause: error, stackTrace: stackTrace),
  };

  if (failure is UnexpectedFailure) {
    AppLogger.error(
      'Unexpected error',
      tag: 'error',
      error: error,
      stackTrace: stackTrace,
    );
  }
  return failure;
}

Failure _mapDio(DioException e, StackTrace st) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
    case DioExceptionType.connectionError:
      return NetworkFailure(cause: e, stackTrace: st);
    case DioExceptionType.badCertificate:
      return NetworkFailure(
        message: 'Secure connection could not be established.',
        cause: e,
        stackTrace: st,
      );
    case DioExceptionType.cancel:
      return UnexpectedFailure(
        message: 'Request cancelled.',
        cause: e,
        stackTrace: st,
      );
    case DioExceptionType.badResponse:
      return _mapStatus(e, st);
    case DioExceptionType.unknown:
      return UnexpectedFailure(cause: e, stackTrace: st);
  }
}

Failure _mapStatus(DioException e, StackTrace st) {
  final status = e.response?.statusCode;
  final problem = _Problem.parse(e.response?.data);

  return switch (status) {
    401 => UnauthorizedFailure(code: problem.code, cause: e, stackTrace: st),
    400 || 409 || 422 => ValidationFailure(
      message: problem.detail ?? 'Some of the information provided is invalid.',
      code: problem.code,
      fieldErrors: problem.fieldErrors,
      cause: e,
      stackTrace: st,
    ),
    429 => ServerFailure(
      message:
          problem.detail ??
          'Too many attempts. Please wait a moment and try again.',
      code: problem.code ?? ApiErrorCodes.rateLimited,
      statusCode: status,
      cause: e,
      stackTrace: st,
    ),
    _ => ServerFailure(
      message:
          problem.detail ??
          'Something went wrong on our side. Please try again.',
      code: problem.code,
      statusCode: status,
      cause: e,
      stackTrace: st,
    ),
  };
}

/// The parts of an RFC 9457 Problem Details body the app uses
/// (`docs/API.md`, "Errors"). Tolerates any other body shape.
final class _Problem {
  const _Problem({this.detail, this.code, this.fieldErrors = const {}});

  factory _Problem.parse(Object? body) {
    if (body is! Map) return const _Problem();
    final errors = body['errors'];
    return _Problem(
      // `message` is accepted too, for servers that don't use `detail`.
      detail:
          _nonEmptyString(body['detail']) ?? _nonEmptyString(body['message']),
      code: _nonEmptyString(body['code']),
      fieldErrors: errors is Map
          ? errors.map((key, value) => MapEntry('$key', '$value'))
          : const {},
    );
  }

  final String? detail;
  final String? code;
  final Map<String, String> fieldErrors;

  static String? _nonEmptyString(Object? value) =>
      value is String && value.trim().isNotEmpty ? value : null;
}
