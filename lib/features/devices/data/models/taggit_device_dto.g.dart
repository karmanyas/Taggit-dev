// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'taggit_device_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_TaggitDeviceDto _$TaggitDeviceDtoFromJson(Map<String, dynamic> json) =>
    _TaggitDeviceDto(
      id: json['id'] as String,
      name: json['name'] as String,
      addedAt: DateTime.parse(json['addedAt'] as String),
      lastSeenAt: json['lastSeenAt'] == null
          ? null
          : DateTime.parse(json['lastSeenAt'] as String),
      lastLatitude: (json['lastLatitude'] as num?)?.toDouble(),
      lastLongitude: (json['lastLongitude'] as num?)?.toDouble(),
    );

Map<String, dynamic> _$TaggitDeviceDtoToJson(_TaggitDeviceDto instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'addedAt': instance.addedAt.toIso8601String(),
      'lastSeenAt': ?instance.lastSeenAt?.toIso8601String(),
      'lastLatitude': ?instance.lastLatitude,
      'lastLongitude': ?instance.lastLongitude,
    };
