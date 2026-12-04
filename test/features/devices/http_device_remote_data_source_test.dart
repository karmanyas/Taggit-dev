import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/network/api_endpoints.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/features/devices/data/datasources/device_data_sources.dart';
import 'package:taggit/features/devices/data/repositories/device_repository_impl.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/repositories/device_repository.dart';

import '../../helpers/fake_http.dart';

const _bagId = 'DC:0D:30:32:71:50';
const _bagPath = '/devices/DC%3A0D%3A30%3A32%3A71%3A50';

Map<String, Object?> _bag({String name = 'Bag', String? lastSeenAt}) => {
  'id': _bagId,
  'name': name,
  'addedAt': '2026-12-01T09:00:00Z',
  'lastSeenAt': ?lastSeenAt,
};

void main() {
  late FakeApi api;
  late HttpDeviceRemoteDataSource remote;
  late DeviceRepositoryImpl repository;

  setUp(() {
    api = FakeApi();
    remote = HttpDeviceRemoteDataSource(
      Dio(BaseOptions(baseUrl: 'https://api.test.invalid/v1'))
        ..httpClientAdapter = api,
    );
    repository = DeviceRepositoryImpl(
      local: DeviceLocalDataSource(
        store: InMemoryKeyValueStore(),
        userId: 'u1',
      ),
      remote: remote,
    );
  });

  test('device ids are percent-encoded in paths', () {
    expect(ApiEndpoints.device(_bagId), _bagPath);
    expect(ApiEndpoints.deviceLastSeen(_bagId), '$_bagPath/last-seen');
  });

  test('register posts id and name and stores the result', () async {
    api.on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()));

    final result = await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: ' Bag ',
    );

    expect(api.requests.single.data, {'id': _bagId, 'name': 'Bag'});
    expect(result.valueOrNull?.addedAt, DateTime.utc(2026, 12, 1, 9));
    expect((await repository.loadDevices()).valueOrNull, hasLength(1));
  });

  test('409 conflicts arrive as DeviceErrors codes', () async {
    api.on(
      'POST',
      ApiEndpoints.devices,
      (_) => FakeReply.problem(409, ApiErrorCodes.deviceAlreadyRegistered),
    );
    final mine = await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );

    api.on(
      'POST',
      ApiEndpoints.devices,
      (_) => FakeReply.problem(
        409,
        ApiErrorCodes.deviceRegisteredToAnotherAccount,
      ),
    );
    final theirs = await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );

    expect(mine.failureOrNull?.code, DeviceErrors.alreadyAdded);
    expect(theirs.failureOrNull?.code, DeviceErrors.ownedByAnotherAccount);
  });

  test('sync replaces the cache but keeps a newer local sighting', () async {
    api
      ..on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()))
      ..on('PUT', '$_bagPath/last-seen', (_) => const FakeReply(204));
    await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );
    final seen = DateTime.utc(2026, 12, 3, 10);
    await repository.recordSighting(
      id: _bagId,
      seenAt: seen,
      location: const GeoPoint(17.4, 78.5),
    );

    api.on(
      'GET',
      ApiEndpoints.devices,
      (_) => FakeReply(200, {
        'items': [_bag(name: 'Gym bag', lastSeenAt: '2026-12-03T09:00:00Z')],
      }),
    );
    final synced = (await repository.syncDevices()).valueOrNull!.single;

    expect(synced.name, 'Gym bag');
    expect(synced.lastSeenAt, seen);
    expect(synced.lastLocation, const GeoPoint(17.4, 78.5));
  });

  test('sync drops TAGGITs removed on another phone', () async {
    api
      ..on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()))
      ..on(
        'GET',
        ApiEndpoints.devices,
        (_) => const FakeReply(200, {'items': <Object>[]}),
      );
    await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );

    await repository.syncDevices();

    expect((await repository.loadDevices()).valueOrNull, isEmpty);
  });

  test('recordSighting reports UTC time and location', () async {
    api
      ..on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()))
      ..on('PUT', '$_bagPath/last-seen', (_) => const FakeReply(204));
    await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );

    await repository.recordSighting(
      id: _bagId,
      seenAt: DateTime.utc(2026, 12, 3, 10, 15, 30),
      location: const GeoPoint(17.385, 78.4867),
    );
    await pumpEventQueue();

    expect(api.sentTo('$_bagPath/last-seen').single.data, {
      'seenAt': '2026-12-03T10:15:30.000Z',
      'latitude': 17.385,
      'longitude': 78.4867,
    });
  });

  test('a failed last-seen report does not fail the sighting', () async {
    api
      ..on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()))
      ..on('PUT', '$_bagPath/last-seen', offline);
    await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );

    final result = await repository.recordSighting(
      id: _bagId,
      seenAt: DateTime.utc(2026, 12, 3, 10),
    );
    await pumpEventQueue();

    expect(result.isOk, isTrue);
  });

  test('removing a TAGGIT the server no longer has succeeds', () async {
    api
      ..on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()))
      ..on(
        'DELETE',
        _bagPath,
        (_) => FakeReply.problem(404, ApiErrorCodes.deviceNotFound),
      );
    await repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );

    expect((await repository.remove(_bagId)).isOk, isTrue);
    expect((await repository.loadDevices()).valueOrNull, isEmpty);
  });

  test('a sync in flight cannot erase a registration', () async {
    api
      ..on('GET', ApiEndpoints.devices, (_) async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return const FakeReply(200, {'items': <Object>[]});
      })
      ..on('POST', ApiEndpoints.devices, (_) => FakeReply(201, _bag()));

    final sync = repository.syncDevices();
    final register = repository.register(
      tag: const TagIdentity(id: _bagId),
      name: 'Bag',
    );
    await Future.wait([sync, register]);

    expect((await repository.loadDevices()).valueOrNull, hasLength(1));
  });
}
