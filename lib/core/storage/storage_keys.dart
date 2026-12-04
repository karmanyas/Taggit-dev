/// Central registry of every persisted key. Keeping them in one place avoids
/// collisions and makes "clear user data on sign-out" auditable.
abstract final class SecureKeys {
  static const accessToken = 'auth.access_token';
  static const refreshToken = 'auth.refresh_token';
  static const cachedUser = 'auth.cached_user';
}

abstract final class PrefKeys {
  /// Per install: the OS permission prompts have been shown.
  static const permissionsOnboarded = 'onboarding.permissions_done';

  /// Per install: out-of-range alerts switch in Settings (default on).
  static const outOfRangeAlerts = 'alerts.out_of_range';

  /// Per phone: RSSI measured at 1 m for each TAGGIT (Calibrate distance).
  static const distanceCalibrations = 'devices.distance_calibrations';

  /// Per TAGGIT: what it reported over Bluetooth (battery, model).
  static String tagInfo(String tagId) => 'tag_info.$tagId';

  /// Per user: locally cached list of registered TAGGITs.
  static String devices(String userId) => 'devices.$userId';

  /// Mock mode only (`USE_MOCK_API=true`): the fake server's copy of a
  /// user's TAGGITs.
  static String mockServerDevices(String userId) =>
      'mock_server.devices.$userId';
}
