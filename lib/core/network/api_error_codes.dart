/// Stable `code` values from the API's Problem Details error bodies.
///
/// The full list and the server behaviour behind each one are in
/// `docs/API.md` and `docs/api/openapi.yaml`.
abstract final class ApiErrorCodes {
  static const validationFailed = 'validation_failed';
  static const rateLimited = 'rate_limited';

  // Sign-in
  static const invalidCode = 'invalid_code';
  static const codeExpired = 'code_expired';
  static const tooManyAttempts = 'too_many_attempts';
  static const invalidRefreshToken = 'invalid_refresh_token';

  // Devices
  static const deviceAlreadyRegistered = 'device_already_registered';
  static const deviceRegisteredToAnotherAccount =
      'device_registered_to_another_account';
  static const deviceNotFound = 'device_not_found';
}
