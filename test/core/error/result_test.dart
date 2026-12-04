import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/error/result.dart';

void main() {
  group('Result', () {
    test('map transforms Ok and passes Err through', () {
      const Result<int> ok = Ok(2);
      const Result<int> err = Err(NetworkFailure());

      expect(ok.map((v) => v * 10).valueOrNull, 20);
      expect(err.map((v) => v * 10).failureOrNull, isA<NetworkFailure>());
    });

    test('fold selects the right branch', () {
      const Result<String> ok = Ok('a');
      expect(ok.fold(ok: (v) => 'ok:$v', err: (f) => 'err'), 'ok:a');
    });
  });

  group('runGuarded', () {
    test('wraps the value in Ok', () async {
      final result = await runGuarded(() async => 42);
      expect(result, isA<Ok<int>>());
      expect(result.valueOrNull, 42);
    });

    test('maps a 401 DioException to UnauthorizedFailure', () async {
      final request = RequestOptions(path: '/x');
      final result = await runGuarded<void>(
        () => throw DioException(
          requestOptions: request,
          type: DioExceptionType.badResponse,
          response: Response<void>(requestOptions: request, statusCode: 401),
        ),
      );
      expect(result.failureOrNull, isA<UnauthorizedFailure>());
    });

    test('maps a connection error to NetworkFailure', () async {
      final result = await runGuarded<void>(
        () => throw DioException.connectionError(
          requestOptions: RequestOptions(path: '/x'),
          reason: 'offline',
        ),
      );
      expect(result.failureOrNull, isA<NetworkFailure>());
    });

    test('maps a 422 with field errors to ValidationFailure', () async {
      final request = RequestOptions(path: '/x');
      final result = await runGuarded<void>(
        () => throw DioException(
          requestOptions: request,
          type: DioExceptionType.badResponse,
          response: Response<Map<String, dynamic>>(
            requestOptions: request,
            statusCode: 422,
            data: {
              'message': 'Invalid input',
              'errors': {'email': 'taken'},
            },
          ),
        ),
      );
      final failure = result.failureOrNull;
      expect(failure, isA<ValidationFailure>());
      expect(failure!.message, 'Invalid input');
      expect((failure as ValidationFailure).fieldErrors, {'email': 'taken'});
    });

    test('passes a thrown Failure through unchanged', () async {
      const original = ServerFailure(statusCode: 503);
      final result = await runGuarded<void>(() => throw original);
      expect(identical(result.failureOrNull, original), isTrue);
    });
  });
}
