import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/network/api_error_codes.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/features/devices/data/datasources/device_data_sources.dart';
import 'package:taggit/features/devices/data/repositories/device_repository_impl.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/repositories/device_repository.dart';

void main() {
  const bag = TagIdentity(id: 'E1:FB:F8:CA:8F:82');
  const laptop = TagIdentity(id: 'DC:0D:30:32:71:50');
  late InMemoryKeyValueStore store;
  late DeviceRepositoryImpl repository;

  DeviceRepositoryImpl repoFor(String userId) => DeviceRepositoryImpl(
    local: DeviceLocalDataSource(store: store, userId: userId),
    remote: FakeDeviceRemoteDataSource(latency: Duration.zero),
  );

  setUp(() {
    store = InMemoryKeyValueStore();
    repository = repoFor('u1');
  });

  test('starts empty', () async {
    expect((await repository.loadDevices()).valueOrNull, isEmpty);
  });

  test('register persists the device', () async {
    final result = await repository.register(tag: bag, name: '  Taggit bag ');

    expect(result.valueOrNull?.name, 'Taggit bag');
    final reloaded = (await repoFor('u1').loadDevices()).valueOrNull!;
    expect(reloaded.map((d) => d.id), [bag.id]);
  });

  test(
    'registering the same tag twice is a duplicate ValidationFailure',
    () async {
      await repository.register(tag: bag, name: 'Bag');
      final again = await repository.register(tag: bag, name: 'Bag 2');

      expect(again.failureOrNull, isA<ValidationFailure>());
      expect(again.failureOrNull?.code, DeviceErrors.alreadyAdded);
    },
  );

  test('devices are stored per user', () async {
    await repository.register(tag: bag, name: 'Bag');
    expect((await repoFor('u2').loadDevices()).valueOrNull, isEmpty);
  });

  test('rename and remove', () async {
    await repository.register(tag: bag, name: 'Bag');
    await repository.register(tag: laptop, name: 'Laptop');

    final renamed = await repository.rename(id: bag.id, name: 'Gym bag');
    expect(renamed.valueOrNull?.name, 'Gym bag');

    await repository.remove(laptop.id);
    final left = (await repository.loadDevices()).valueOrNull!;
    expect(left.map((d) => d.name), ['Gym bag']);
  });

  test(
    'recordSighting stores time and location, keeping old location if none',
    () async {
      await repository.register(tag: bag, name: 'Bag');
      final t1 = DateTime.utc(2026, 12, 3, 10);
      final t2 = DateTime.utc(2026, 12, 3, 11);

      await repository.recordSighting(
        id: bag.id,
        seenAt: t1,
        location: const GeoPoint(17.4, 78.5),
      );
      final second = await repository.recordSighting(id: bag.id, seenAt: t2);

      final device = second.valueOrNull!;
      expect(device.lastSeenAt, t2);
      expect(device.lastLocation, const GeoPoint(17.4, 78.5));
    },
  );

  test(
    'an older sighting (arriving late from the background) changes nothing',
    () async {
      await repository.register(tag: bag, name: 'Bag');
      final newer = DateTime.utc(2026, 12, 3, 11);
      await repository.recordSighting(
        id: bag.id,
        seenAt: newer,
        location: const GeoPoint(17.4, 78.5),
      );

      final result = await repository.recordSighting(
        id: bag.id,
        seenAt: DateTime.utc(2026, 12, 3, 10),
        location: const GeoPoint(1, 1),
      );

      final device = result.valueOrNull!;
      expect(device.lastSeenAt, newer);
      expect(device.lastLocation, const GeoPoint(17.4, 78.5));
    },
  );

  test('unknown device id is a failure, not an exception', () async {
    final result = await repository.rename(id: 'AA:AA:AA:AA:AA:AA', name: 'x');
    expect(result.failureOrNull?.code, ApiErrorCodes.deviceNotFound);
  });
}
