/// Relative API paths, resolved against `AppConfig.apiBaseUrl` (which
/// includes the version, e.g. `https://api.taggit.example/v1`).
///
/// The contract behind every path is `docs/api/openapi.yaml`; keep paths here
/// so a contract change is a one-file edit.
abstract final class ApiEndpoints {
  // Auth (email one-time code)
  static const otpRequest = '/auth/otp/request';
  static const otpVerify = '/auth/otp/verify';
  static const tokenRefresh = '/auth/token/refresh';
  static const logout = '/auth/logout';

  // Account
  static const me = '/me';

  // Devices
  static const devices = '/devices';
  static String device(String id) => '/devices/${Uri.encodeComponent(id)}';
  static String deviceLastSeen(String id) => '${device(id)}/last-seen';
}
