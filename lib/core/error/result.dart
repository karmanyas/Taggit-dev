import 'package:taggit/core/error/exception_mapper.dart';
import 'package:taggit/core/error/failure.dart';

/// Explicit success / failure return type for repositories.
///
/// Repositories never throw across the domain boundary; they return a
/// [Result]. Callers handle both branches with an exhaustive `switch`:
///
/// ```dart
/// switch (await repo.signIn(...)) {
///   case Ok(:final value): ...
///   case Err(:final failure): ...
/// }
/// ```
sealed class Result<T> {
  const Result();

  const factory Result.ok(T value) = Ok<T>;
  const factory Result.err(Failure failure) = Err<T>;

  bool get isOk => this is Ok<T>;
  bool get isErr => this is Err<T>;

  /// The value if this is [Ok], otherwise `null`.
  T? get valueOrNull => switch (this) {
    Ok(:final value) => value,
    Err() => null,
  };

  /// The failure if this is [Err], otherwise `null`.
  Failure? get failureOrNull => switch (this) {
    Ok() => null,
    Err(:final failure) => failure,
  };

  R fold<R>({
    required R Function(T value) ok,
    required R Function(Failure failure) err,
  }) => switch (this) {
    Ok(:final value) => ok(value),
    Err(:final failure) => err(failure),
  };

  Result<R> map<R>(R Function(T value) transform) => switch (this) {
    Ok(:final value) => Ok(transform(value)),
    Err(:final failure) => Err(failure),
  };
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;

  @override
  String toString() => 'Ok($value)';
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;

  @override
  String toString() => 'Err($failure)';
}

/// Runs [body] and converts any thrown error into an [Err] via
/// [mapExceptionToFailure]. Use this at the edge of every repository method.
Future<Result<T>> runGuarded<T>(Future<T> Function() body) async {
  try {
    return Ok(await body());
  } catch (error, stackTrace) {
    return Err(mapExceptionToFailure(error, stackTrace));
  }
}
