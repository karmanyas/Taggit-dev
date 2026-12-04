import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/network/network_providers.dart';
import 'package:taggit/features/alerts/alerts_providers.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/data/ble/distance_calibrator.dart';
import 'package:taggit/features/devices/data/ble/shared_scan.dart';
import 'package:taggit/features/devices/data/ble/tag_connector.dart';
import 'package:taggit/features/devices/data/ble/tag_link.dart';
import 'package:taggit/features/devices/data/datasources/device_data_sources.dart';
import 'package:taggit/features/devices/data/repositories/device_repository_impl.dart';
import 'package:taggit/features/devices/domain/repositories/device_repository.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';

/// Dependency wiring for the devices feature.

final locationServiceProvider = Provider<LocationService>(
  (ref) => const GeolocatorLocationService(),
);

final deviceRemoteDataSourceProvider = Provider<DeviceRemoteDataSource>((ref) {
  if (!ref.watch(appConfigProvider).useMockApi) {
    return HttpDeviceRemoteDataSource(ref.watch(dioProvider));
  }
  return FakeDeviceRemoteDataSource(
    store: ref.watch(keyValueStoreProvider),
    userId: ref.watch(currentUserProvider.select((u) => u?.id)) ?? 'anonymous',
  );
});

/// Scoped to the signed-in user: switching accounts swaps the device list.
final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  final userId =
      ref.watch(currentUserProvider.select((u) => u?.id)) ?? 'anonymous';
  return DeviceRepositoryImpl(
    local: DeviceLocalDataSource(
      store: ref.watch(keyValueStoreProvider),
      userId: userId,
    ),
    remote: ref.watch(deviceRemoteDataSourceProvider),
  );
});

final bleScannerProvider = Provider<BleScanner>((ref) {
  if (!ref.watch(appConfigProvider).useSimulatedBle) {
    return const UniversalBleScanner();
  }
  final simulated = SimulatedBleScanner(
    targets: () =>
        ref.read(devicesControllerProvider).value?.map((d) => d.id) ??
        const <String>[],
  );
  ref.onDispose(simulated.dispose);
  return simulated;
});

/// The one Bluetooth scan everything shares.
final sharedScanProvider = Provider<SharedScan>(
  (ref) => SharedScan(ref.watch(bleScannerProvider)),
);

/// Measures a TAGGIT's signal at a known distance (Calibrate distance).
final distanceCalibratorProvider = Provider<DistanceCalibrator>(
  (ref) => DistanceCalibrator(ref.watch(sharedScanProvider)),
);

/// Finds a TAGGIT by radio and reads its battery and model.
final tagLinkProvider = Provider<TagLink>((ref) {
  final store = TagInfoStore(ref.watch(keyValueStoreProvider));
  if (ref.watch(appConfigProvider).useSimulatedBle) {
    return SimulatedTagLink(store);
  }
  final monitor = ref.watch(backgroundMonitorProvider);
  return BleTagLink(
    scanner: ref.watch(bleScannerProvider),
    scan: ref.watch(sharedScanProvider),
    connector: const UniversalBleTagConnector(),
    store: store,
    beforeConnect: (tagId) =>
        monitor.suspendTag(tagId, const Duration(seconds: 45)),
  );
});

/// Current Bluetooth radio state, kept up to date.
final bleAvailabilityProvider = StreamProvider<BleAvailability>((ref) async* {
  final scanner = ref.watch(bleScannerProvider);
  yield await scanner.availability();
  yield* scanner.availabilityChanges();
});

/// Ticks every few seconds so "Last seen" and "Nearby" stay current.
final nowTickerProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 5), (_) => DateTime.now());
});
