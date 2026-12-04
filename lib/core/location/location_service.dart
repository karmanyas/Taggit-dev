import 'package:geolocator/geolocator.dart';
import 'package:taggit/core/logging/app_logger.dart';

/// A latitude/longitude pair.
final class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'GeoPoint($latitude, $longitude)';
}

/// The phone's location, used to remember where a TAGGIT was last seen.
abstract interface class LocationService {
  /// Best-effort current location; `null` if unavailable or not permitted.
  Future<GeoPoint?> currentLocation();
}

/// Backed by Google Play services' fused location provider on Android and
/// Core Location on iOS (via geolocator).
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<GeoPoint?> currentLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          permission == LocationPermission.unableToDetermine) {
        return null;
      }
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 10),
        ),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on Object catch (e) {
      AppLogger.warning(
        'Current location unavailable',
        tag: 'location',
        error: e,
      );
      try {
        final last = await Geolocator.getLastKnownPosition();
        return last == null ? null : GeoPoint(last.latitude, last.longitude);
      } on Object {
        return null;
      }
    }
  }
}

/// Returns a fixed point. Tests and simulated mode.
class FakeLocationService implements LocationService {
  FakeLocationService([this.point]);

  GeoPoint? point;

  @override
  Future<GeoPoint?> currentLocation() async => point;
}
