import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/network/api_endpoints.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/devices/data/models/taggit_device_dto.dart';

/// On-device cache of the user's TAGGITs (one JSON list per user).
class DeviceLocalDataSource {
  DeviceLocalDataSource({required this._store, required String userId})
    : _key = PrefKeys.devices(userId);

  final KeyValueStore _store;
  final String _key;

  List<TaggitDeviceDto> readAll() => _decodeList(_store.getString(_key));

  Future<void> writeAll(List<TaggitDeviceDto> devices) =>
      _store.setString(_key, _encodeList(devices));
}

/// The device endpoints of `docs/api/openapi.yaml`. May throw; the
/// repository maps errors.
abstract interface class DeviceRemoteDataSource {
  Future<List<TaggitDeviceDto>> fetchAll();
  Future<TaggitDeviceDto> register({required String id, required String name});
  Future<void> rename({required String id, required String name});

  /// Succeeds if the TAGGIT is already gone.
  Future<void> remove(String id);

  Future<void> reportLastSeen({
    required String id,
    required DateTime seenAt,
    GeoPoint? location,
  });
}

class HttpDeviceRemoteDataSource implements DeviceRemoteDataSource {
  HttpDeviceRemoteDataSource(this._dio);

  final Dio _dio;

  @override
  Future<List<TaggitDeviceDto>> fetchAll() async {
    final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.devices);
    final items = response.data!['items'] as List<dynamic>;
    return [
      for (final item in items)
        TaggitDeviceDto.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<TaggitDeviceDto> register({
    required String id,
    required String name,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.devices,
      data: {'id': id, 'name': name},
    );
    return TaggitDeviceDto.fromJson(response.data!);
  }

  @override
  Future<void> rename({required String id, required String name}) async {
    await _dio.patch<void>(ApiEndpoints.device(id), data: {'name': name});
  }

  @override
  Future<void> remove(String id) async {
    try {
      await _dio.delete<void>(ApiEndpoints.device(id));
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
    }
  }

  @override
  Future<void> reportLastSeen({
    required String id,
    required DateTime seenAt,
    GeoPoint? location,
  }) async {
    await _dio.put<void>(
      ApiEndpoints.deviceLastSeen(id),
      data: {
        'seenAt': seenAt.toUtc().toIso8601String(),
        'latitude': ?location?.latitude,
        'longitude': ?location?.longitude,
      },
    );
  }
}

/// Stand-in for the API while `USE_MOCK_API=true`. Behaves like the server
/// (keeps each user's TAGGITs, rejects duplicates with the API's error code)
/// and persists in [store] so the list survives restarts.
class FakeDeviceRemoteDataSource implements DeviceRemoteDataSource {
  FakeDeviceRemoteDataSource({
    KeyValueStore? store,
    this._userId = 'anonymous',
    this.latency = const Duration(milliseconds: 500),
    DateTime Function()? clock,
  }) : _store = store ?? InMemoryKeyValueStore(),
       _now = clock ?? DateTime.now;

  final KeyValueStore _store;
  final String _userId;
  final Duration latency;
  final DateTime Function() _now;

  String get _key => PrefKeys.mockServerDevices(_userId);

  List<TaggitDeviceDto> _read() => _decodeList(
    // Until the mock server has its own copy, start from the app's cache so
    // TAGGITs added before the mock server existed are kept.
    _store.getString(_key) ?? _store.getString(PrefKeys.devices(_userId)),
  );

  Future<void> _write(List<TaggitDeviceDto> devices) =>
      _store.setString(_key, _encodeList(devices));

  @override
  Future<List<TaggitDeviceDto>> fetchAll() async {
    await Future<void>.delayed(latency);
    return _read();
  }

  @override
  Future<TaggitDeviceDto> register({
    required String id,
    required String name,
  }) async {
    await Future<void>.delayed(latency);
    final all = _read();
    if (all.any((d) => d.id == id)) {
      throw const ValidationFailure(
        message: 'This TAGGIT is already in your list.',
        code: ApiErrorCodes.deviceAlreadyRegistered,
      );
    }
    final created = TaggitDeviceDto(id: id, name: name, addedAt: _now());
    await _write([...all, created]);
    return created;
  }

  @override
  Future<void> rename({required String id, required String name}) async {
    await Future<void>.delayed(latency);
    final all = _read();
    final index = all.indexWhere((d) => d.id == id);
    if (index < 0) {
      throw const ServerFailure(
        message: 'This TAGGIT is no longer registered to you.',
        code: ApiErrorCodes.deviceNotFound,
        statusCode: 404,
      );
    }
    all[index] = all[index].copyWith(name: name);
    await _write(all);
  }

  @override
  Future<void> remove(String id) async {
    await Future<void>.delayed(latency);
    await _write([
      for (final d in _read())
        if (d.id != id) d,
    ]);
  }

  @override
  Future<void> reportLastSeen({
    required String id,
    required DateTime seenAt,
    GeoPoint? location,
  }) async {
    await Future<void>.delayed(latency);
    final all = _read();
    final index = all.indexWhere((d) => d.id == id);
    if (index < 0) return;
    final previous = all[index].lastSeenAt;
    if (previous != null && !seenAt.isAfter(previous)) return;
    all[index] = all[index].copyWith(
      lastSeenAt: seenAt,
      lastLatitude: location?.latitude ?? all[index].lastLatitude,
      lastLongitude: location?.longitude ?? all[index].lastLongitude,
    );
    await _write(all);
  }
}

List<TaggitDeviceDto> _decodeList(String? raw) {
  if (raw == null) return [];
  final list = jsonDecode(raw) as List<dynamic>;
  return [
    for (final item in list)
      TaggitDeviceDto.fromJson(item as Map<String, dynamic>),
  ];
}

String _encodeList(List<TaggitDeviceDto> devices) =>
    jsonEncode([for (final d in devices) d.toJson()]);
