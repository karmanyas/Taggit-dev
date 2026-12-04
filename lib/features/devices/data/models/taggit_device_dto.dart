import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';

part 'taggit_device_dto.freezed.dart';
part 'taggit_device_dto.g.dart';

/// Wire / storage format of a TAGGIT.
@freezed
abstract class TaggitDeviceDto with _$TaggitDeviceDto {
  const factory TaggitDeviceDto({
    required String id,
    required String name,
    required DateTime addedAt,
    DateTime? lastSeenAt,
    double? lastLatitude,
    double? lastLongitude,
  }) = _TaggitDeviceDto;

  factory TaggitDeviceDto.fromJson(Map<String, dynamic> json) =>
      _$TaggitDeviceDtoFromJson(json);

  factory TaggitDeviceDto.fromDomain(TaggitDevice d) => TaggitDeviceDto(
    id: d.id,
    name: d.name,
    addedAt: d.addedAt,
    lastSeenAt: d.lastSeenAt,
    lastLatitude: d.lastLocation?.latitude,
    lastLongitude: d.lastLocation?.longitude,
  );
}

extension TaggitDeviceDtoMapper on TaggitDeviceDto {
  TaggitDevice toDomain() {
    final lat = lastLatitude;
    final lng = lastLongitude;
    return TaggitDevice(
      id: id,
      name: name,
      addedAt: addedAt,
      lastSeenAt: lastSeenAt,
      lastLocation: (lat != null && lng != null) ? GeoPoint(lat, lng) : null,
    );
  }
}
