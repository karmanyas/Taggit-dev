import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/app/app.dart';
import 'package:taggit/core/config/app_config.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/core/storage/secure_store.dart';
import 'package:taggit/features/alerts/alerts_providers.dart';
import 'package:taggit/features/auth/auth_providers.dart';
import 'package:taggit/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/data/datasources/device_data_sources.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';

import 'fake_background_monitor.dart';

const testConfig = AppConfig(
  environment: AppEnvironment.dev,
  apiBaseUrl: 'https://api.test.invalid',
  useMockApi: true,
  enableNetworkLogs: false,
);

/// Bluetooth scanner driven by the test.
class FakeBleScanner implements BleScanner {
  FakeBleScanner({this.state = BleAvailability.poweredOn});

  BleAvailability state;
  bool scanning = false;
  final _sightings = StreamController<BleSighting>.broadcast();

  void emit(BleSighting sighting) => _sightings.add(sighting);

  @override
  Future<BleAvailability> availability() async => state;

  @override
  Stream<BleAvailability> availabilityChanges() => const Stream.empty();

  @override
  Stream<BleSighting> get sightings => _sightings.stream;

  @override
  Future<void> startScan() async => scanning = true;

  @override
  Future<void> stopScan() async => scanning = false;

  @override
  Future<bool> requestEnable() async => true;
}

/// Every platform dependency of the app, replaced by an in-memory fake.
class TestHarness {
  TestHarness({FakeBackgroundMonitor? monitor})
    : monitor = monitor ?? FakeBackgroundMonitor();

  final ble = FakeBleScanner();
  final permissions = FakePermissionService();
  final location = FakeLocationService(const GeoPoint(17.385, 78.4867));
  final prefs = InMemoryKeyValueStore();
  final secure = InMemorySecureStore();
  final FakeBackgroundMonitor monitor;

  List<Override> get overrides => [
    appConfigProvider.overrideWithValue(testConfig),
    keyValueStoreProvider.overrideWithValue(prefs),
    secureStoreProvider.overrideWithValue(secure),
    authRemoteDataSourceProvider.overrideWithValue(
      FakeAuthRemoteDataSource(latency: Duration.zero),
    ),
    deviceRemoteDataSourceProvider.overrideWith(
      (ref) => FakeDeviceRemoteDataSource(
        store: prefs,
        userId:
            ref.watch(currentUserProvider.select((u) => u?.id)) ?? 'anonymous',
        latency: Duration.zero,
      ),
    ),
    permissionServiceProvider.overrideWithValue(permissions),
    bleScannerProvider.overrideWithValue(ble),
    locationServiceProvider.overrideWithValue(location),
    backgroundMonitorProvider.overrideWithValue(monitor),
    nowTickerProvider.overrideWith((ref) => Stream.value(DateTime.now())),
  ];
}

/// Pumps the real app on a phone-sized screen with all fakes installed.
Future<TestHarness> pumpTaggitApp(
  WidgetTester tester, {
  TestHarness? harness,
}) async {
  tester.view
    ..physicalSize = const Size(1080, 2400)
    ..devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final h = harness ?? TestHarness();
  await tester.pumpWidget(
    ProviderScope(overrides: h.overrides, child: const TaggitApp()),
  );
  await tester.pumpAndSettle();
  return h;
}

/// The app's provider container, for driving state directly.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(TaggitApp)));
