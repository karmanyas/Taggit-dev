import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/devices/data/datasources/device_data_sources.dart';
import 'package:taggit/features/devices/data/models/taggit_device_dto.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';

void main() {
  final cachedOnly = TaggitDeviceDto(
    id: 'AA:AA:AA:AA:AA:AA',
    name: 'Old',
    addedAt: DateTime.utc(2026, 12),
  );
  final onServer = TaggitDeviceDto(
    id: 'BB:BB:BB:BB:BB:BB',
    name: 'Keys',
    addedAt: DateTime.utc(2026, 12, 2),
  );

  test('shows the cached list first, then the server list', () async {
    final store = InMemoryKeyValueStore();
    await DeviceLocalDataSource(
      store: store,
      userId: 'u1',
    ).writeAll([cachedOnly]);
    await store.setString(
      PrefKeys.mockServerDevices('u1'),
      jsonEncode([onServer.toJson()]),
    );

    final container = ProviderContainer(
      overrides: [
        currentUserProvider.overrideWithValue(
          const User(id: 'u1', email: 'jane@taggit.dev', displayName: 'Jane'),
        ),
        keyValueStoreProvider.overrideWithValue(store),
        deviceRemoteDataSourceProvider.overrideWithValue(
          FakeDeviceRemoteDataSource(
            store: store,
            userId: 'u1',
            latency: Duration.zero,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
    container.listen(devicesControllerProvider, (_, _) {});

    final first = await container.read(devicesControllerProvider.future);
    expect(first.map((d) => d.name), ['Old']);

    await pumpEventQueue();
    final synced = container.read(devicesControllerProvider).value!;
    expect(synced.map((d) => d.name), ['Keys']);
  });
}
