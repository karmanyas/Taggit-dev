import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:taggit/core/logging/app_logger.dart';

/// The runtime permissions TAGGIT needs.
///
/// On Android, [AppPermission.location] counts as granted only when it is
/// *precise*: TAGGIT's Bluetooth permission doesn't disclaim location, so
/// Android hides Bluetooth tags from an app with approximate location.
enum AppPermission { bluetooth, location, camera, notifications }

/// How much location access the user gave.
enum LocationAccess {
  none,

  /// "Approximate" on Android, Precise Location off on iOS.
  approximate,
  precise,
}

/// OS permission access, behind an interface so tests and previews can fake it.
abstract interface class PermissionService {
  Future<bool> isGranted(AppPermission permission);

  /// Requests one permission (may show several OS dialogs on some platforms).
  Future<bool> request(AppPermission permission);

  /// Requests everything in [requestOrder]; returns what ended up granted.
  Future<Map<AppPermission, bool>> requestAll();

  Future<LocationAccess> locationAccess();

  Future<bool> openSettings();
}

/// The order the OS dialogs appear in during onboarding.
const requestOrder = [
  AppPermission.location,
  AppPermission.camera,
  AppPermission.bluetooth,
  AppPermission.notifications,
];

class PermissionHandlerService implements PermissionService {
  const PermissionHandlerService();

  List<ph.Permission> _platformPermissions(AppPermission permission) =>
      switch (permission) {
        AppPermission.location => [ph.Permission.locationWhenInUse],
        AppPermission.camera => [ph.Permission.camera],
        // Android 12+ splits Bluetooth into scan + connect ("Nearby devices");
        // older Android versions report these as granted automatically.
        AppPermission.bluetooth =>
          defaultTargetPlatform == TargetPlatform.iOS
              ? [ph.Permission.bluetooth]
              : [ph.Permission.bluetoothScan, ph.Permission.bluetoothConnect],
        AppPermission.notifications => [ph.Permission.notification],
      };

  static bool _ok(ph.PermissionStatus s) => s.isGranted || s.isLimited;

  @override
  Future<bool> isGranted(AppPermission permission) async {
    for (final p in _platformPermissions(permission)) {
      if (!_ok(await p.status)) return false;
    }
    return true;
  }

  @override
  Future<bool> request(AppPermission permission) async {
    final statuses = await _platformPermissions(permission).request();
    return statuses.values.every(_ok);
  }

  @override
  Future<Map<AppPermission, bool>> requestAll() async {
    final result = <AppPermission, bool>{};
    for (final permission in requestOrder) {
      result[permission] = await request(permission);
    }
    return result;
  }

  @override
  Future<LocationAccess> locationAccess() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return LocationAccess.none;
      }
      return await Geolocator.getLocationAccuracy() ==
              LocationAccuracyStatus.precise
          ? LocationAccess.precise
          : LocationAccess.approximate;
    } on Object catch (e) {
      AppLogger.warning(
        'Location access unknown',
        tag: 'permissions',
        error: e,
      );
      return LocationAccess.none;
    }
  }

  @override
  Future<bool> openSettings() => ph.openAppSettings();
}

/// Grants (or denies) everything instantly. Tests and previews only.
class FakePermissionService implements PermissionService {
  FakePermissionService({this.grant = true});

  bool grant;
  final requested = <AppPermission>[];

  /// Overrides what [locationAccess] reports (otherwise follows [grant]).
  LocationAccess? location;
  int settingsOpened = 0;

  @override
  Future<bool> isGranted(AppPermission permission) async => grant;

  @override
  Future<bool> request(AppPermission permission) async {
    requested.add(permission);
    return grant;
  }

  @override
  Future<Map<AppPermission, bool>> requestAll() async => {
    for (final p in requestOrder) p: await request(p),
  };

  @override
  Future<LocationAccess> locationAccess() async =>
      location ?? (grant ? LocationAccess.precise : LocationAccess.none);

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}
