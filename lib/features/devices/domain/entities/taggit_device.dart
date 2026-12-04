import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:taggit/core/location/location_service.dart';

part 'taggit_device.freezed.dart';

/// A TAGGIT registered to the signed-in user.
@freezed
abstract class TaggitDevice with _$TaggitDevice {
  const factory TaggitDevice({
    /// Canonical hardware address from the QR code, e.g. `DC:0D:30:32:71:50`.
    required String id,

    /// User-given name ("Laptop bag").
    required String name,
    required DateTime addedAt,

    /// Last time the phone heard this tag over Bluetooth.
    DateTime? lastSeenAt,

    /// Where the phone was at [lastSeenAt].
    GeoPoint? lastLocation,
  }) = _TaggitDevice;
}

/// What a scanned QR / barcode identifies.
final class TagIdentity {
  const TagIdentity({required this.id, this.suggestedName});

  /// Canonical hardware address (`AA:BB:CC:DD:EE:FF`).
  final String id;

  /// Optional name embedded in the code.
  final String? suggestedName;

  @override
  bool operator ==(Object other) =>
      other is TagIdentity &&
      other.id == id &&
      other.suggestedName == suggestedName;

  @override
  int get hashCode => Object.hash(id, suggestedName);

  @override
  String toString() => 'TagIdentity($id, $suggestedName)';
}
