import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';

/// `Failure.code` values for registration conflicts. They equal the API's
/// Problem Details codes (`docs/API.md`), so a conflict found in the local
/// cache and one reported by the server look the same to the UI.
abstract final class DeviceErrors {
  /// Already in this user's list.
  static const alreadyAdded = 'device_already_registered';

  /// Registered to someone else.
  static const ownedByAnotherAccount = 'device_registered_to_another_account';
}

/// The signed-in user's TAGGITs. Never throws; returns a [Result].
abstract interface class DeviceRepository {
  /// The cached list; instant and offline.
  Future<Result<List<TaggitDevice>>> loadDevices();

  /// Replaces the cached list with the server's (keeping the newer last-seen
  /// of the two) and returns it.
  Future<Result<List<TaggitDevice>>> syncDevices();

  /// Registers a scanned tag with the backend and stores it locally.
  Future<Result<TaggitDevice>> register({
    required TagIdentity tag,
    required String name,
  });

  Future<Result<TaggitDevice>> rename({
    required String id,
    required String name,
  });

  Future<Result<void>> remove(String id);

  /// Remembers when (and where) the phone last heard the tag, and reports it
  /// to the server in the background (failures are logged, not returned).
  /// A sighting older than the stored one changes nothing.
  Future<Result<TaggitDevice>> recordSighting({
    required String id,
    required DateTime seenAt,
    GeoPoint? location,
  });
}
