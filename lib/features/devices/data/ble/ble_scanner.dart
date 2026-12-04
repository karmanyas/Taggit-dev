import 'dart:async';
import 'dart:math' as math;

import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:universal_ble/universal_ble.dart';

/// State of the phone's Bluetooth radio, from the app's point of view.
enum BleAvailability {
  unknown,
  unsupported,
  unauthorized,
  poweredOff,
  poweredOn,
}

/// Listens for TAGGIT advertisements. Behind an interface so emulators,
/// tests and demos can use [SimulatedBleScanner].
abstract interface class BleScanner {
  Future<BleAvailability> availability();
  Stream<BleAvailability> availabilityChanges();
  Stream<BleSighting> get sightings;
  Future<void> startScan();
  Future<void> stopScan();

  /// Asks the OS to switch Bluetooth on (Android shows a prompt; iOS can't).
  Future<bool> requestEnable();
}

/// Real Bluetooth LE via `universal_ble` (BSD-3 licensed).
class UniversalBleScanner implements BleScanner {
  const UniversalBleScanner();

  static BleAvailability _map(AvailabilityState s) => switch (s) {
    AvailabilityState.poweredOn => BleAvailability.poweredOn,
    AvailabilityState.poweredOff => BleAvailability.poweredOff,
    AvailabilityState.unauthorized => BleAvailability.unauthorized,
    AvailabilityState.unsupported => BleAvailability.unsupported,
    AvailabilityState.resetting ||
    AvailabilityState.unknown => BleAvailability.unknown,
  };

  @override
  Future<BleAvailability> availability() async =>
      _map(await UniversalBle.getBluetoothAvailabilityState());

  @override
  Stream<BleAvailability> availabilityChanges() =>
      UniversalBle.availabilityStream.map(_map);

  @override
  Stream<BleSighting> get sightings => UniversalBle.scanStream
      .where((d) => d.rssi != null)
      .map(
        (d) => BleSighting(
          deviceId: d.deviceId,
          rssi: d.rssi!,
          // When the radio received the packet, not when Dart got to it: the
          // distance filter's timing depends on it.
          seenAt: switch (d.timestampMicroseconds) {
            final micros? => DateTime.fromMicrosecondsSinceEpoch(micros),
            null => DateTime.now(),
          },
          name: d.name,
          manufacturerData: [for (final m in d.manufacturerDataList) m.payload],
          serviceData: d.serviceData,
        ),
      );

  /// Low-latency scanning on Android: Android's default (low power) listens
  /// about 10% of the time and misses most of a TAGGIT's 1-per-second
  /// broadcasts, which makes distances lag and jump. Legacy advertising only,
  /// so Android 15+ doesn't share the listening time with the Coded PHY
  /// (TAGGITs use legacy 1M advertising). Only while the app is in the
  /// foreground; the background monitor is native and separate.
  @override
  Future<void> startScan() => UniversalBle.startScan(
    platformConfig: PlatformConfig(
      android: AndroidOptions(
        scanMode: AndroidScanMode.lowLatency,
        legacy: true,
      ),
    ),
  );

  @override
  Future<void> stopScan() => UniversalBle.stopScan();

  @override
  Future<bool> requestEnable() => UniversalBle.enableBluetooth();
}

/// Emits plausible sightings for the registered tags once per [interval].
/// Every third tag stays silent so both "Nearby" and "Not detected" show.
/// For emulators (no Bluetooth radio) and demos: `USE_SIMULATED_BLE=true`.
class SimulatedBleScanner implements BleScanner {
  SimulatedBleScanner({
    required this._targets,
    this.interval = const Duration(seconds: 1),
  });

  final Iterable<String> Function() _targets;
  final Duration interval;
  final _controller = StreamController<BleSighting>.broadcast();
  final _rssi = <String, double>{};
  final _random = math.Random(42);
  Timer? _timer;

  @override
  Future<BleAvailability> availability() async => BleAvailability.poweredOn;

  @override
  Stream<BleAvailability> availabilityChanges() => const Stream.empty();

  @override
  Stream<BleSighting> get sightings => _controller.stream;

  @override
  Future<void> startScan() async {
    _timer ??= Timer.periodic(interval, (_) => _emit());
  }

  @override
  Future<void> stopScan() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<bool> requestEnable() async => true;

  void _emit() {
    final ids = _targets().toList();
    for (var i = 0; i < ids.length; i++) {
      if (i % 3 == 1) continue;
      final id = ids[i];
      final previous = _rssi[id] ?? -60.0 - i * 4;
      final next = (previous + _random.nextDouble() * 4 - 2).clamp(
        -85.0,
        -45.0,
      );
      _rssi[id] = next;
      _controller.add(
        BleSighting(deviceId: id, rssi: next.round(), seenAt: DateTime.now()),
      );
    }
  }

  Future<void> dispose() async {
    await stopScan();
    await _controller.close();
  }
}
