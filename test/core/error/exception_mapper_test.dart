import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/error/exception_mapper.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/network/api_error_codes.dart';

Failure _map(int status, Object? body) {
  final request = RequestOptions(path: '/x');
  return mapExceptionToFailure(
    DioException.badResponse(
      statusCode: status,
      requestOptions: request,
      response: Response<Object?>(
        requestOptions: request,
        statusCode: status,
        data: body,
      ),
    ),
    StackTrace.empty,
  );
}

void main() {
  group('Problem Details', () {
    test('400 keeps detail, code and field errors', () {
      final failure = _map(400, {
        'status': 400,
        'code': 'validation_failed',
        'detail': 'Enter a valid email address.',
        'errors': {'email': 'Enter a valid email address.'},
      });

      expect(failure, isA<ValidationFailure>());
      expect(failure.message, 'Enter a valid email address.');
      expect(failure.code, ApiErrorCodes.validationFailed);
      expect((failure as ValidationFailure).fieldErrors, {
        'email': 'Enter a valid email address.',
      });
    });

    test('409 is a ValidationFailure with the conflict code', () {
      final failure = _map(409, {
        'status': 409,
        'code': 'device_registered_to_another_account',
        'detail': 'This TAGGIT is registered to another account.',
      });

      expect(failure, isA<ValidationFailure>());
      expect(failure.code, ApiErrorCodes.deviceRegisteredToAnotherAccount);
    });

    test('429 without a body is rate_limited', () {
      final failure = _map(429, null);

      expect(failure, isA<ServerFailure>());
      expect(failure.code, ApiErrorCodes.rateLimited);
      expect((failure as ServerFailure).statusCode, 429);
    });

    test('401 is UnauthorizedFailure', () {
      expect(_map(401, {'code': 'unauthorized'}), isA<UnauthorizedFailure>());
    });

    test('accepts `message` when there is no `detail`', () {
      expect(_map(500, {'message': 'Maintenance'}).message, 'Maintenance');
    });

    test('a non-JSON body falls back to the default message', () {
      final failure = _map(502, '<html>Bad gateway</html>');

      expect(failure, isA<ServerFailure>());
      expect(failure.code, isNull);
      expect(failure.message, const ServerFailure().message);
    });
  });
}
