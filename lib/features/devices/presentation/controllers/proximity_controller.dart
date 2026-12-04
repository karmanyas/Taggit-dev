import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/data/ble/shared_scan.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/devices/presentation/controllers/distance_calibration_controller.dart';

/// Live proximity per registered tag id, fed by [DeviceMonitor].
///
/// Distance comes from the filtered signal strength and the RSSI expected
/// at 1 m: this phone's own calibration, else the figure the tag announces,
/// else [Proximity.txPowerAt1m].
class ProximityController extends Notifier<Map<String, DeviceProximity>> {
  final _filters = <String, RssiFilter>{};
  final _announced = <String, int>{};

  @override
  Map<String, DeviceProximity> build() {
    // A new calibration applies to the distances on screen straight away.
    ref.listen(distanceCalibrationProvider, (_, _) => _recompute());
    return const {};
  }

  void record(String id, int rssi, DateTime seenAt, {int? announcedRssiAt1m}) {
    if (announcedRssiAt1m != null) _announced[id] = announcedRssiAt1m;
    final filtered = (_filters[id] ??= RssiFilter()).add(rssi, seenAt);
    state = {...state, id: _proximity(id, filtered, seenAt)};
  }

  /// The RSSI this phone should hear from [id] at 1 m.
  num rssiAt1m(String id) =>
      ref.read(distanceCalibrationProvider)[id] ??
      _announced[id] ??
      Proximity.txPowerAt1m;

  void forget(String id) {
    _filters.remove(id);
    _announced.remove(id);
    state = {...state}..remove(id);
  }

  DeviceProximity _proximity(String id, double rssi, DateTime seenAt) =>
      DeviceProximity(
        smoothedRssi: rssi,
        distanceMeters: Proximity.estimateDistanceMeters(
          rssi,
          txPower: rssiAt1m(id),
        ),
        seenAt: seenAt,
      );

  void _recompute() {
    if (state.isEmpty) return;
    state = {
      for (final MapEntry(key: id, value: p) in state.entries)
        id: _proximity(id, p.smoothedRssi, p.seenAt),
    };
  }
}

final proximityProvider =
    NotifierProvider<ProximityController, Map<String, DeviceProximity>>(
      ProximityController.new,
    );

/// Runs the Bluetooth scan while My TAGGITs is on screen and the app is in
/// the foreground, for live distances; pauses otherwise to save battery.
///
/// With the app in the background or closed, the platform's background
/// monitor takes over (out-of-range alerts, see `OutOfRangeAlertsController`).
class DeviceMonitor {
  DeviceMonitor(this._ref);

  /// How often a sighting is written to storage (with location) per tag.
  static const persistEvery = Duration(seconds: 30);

  final Ref _ref;
  final _lastPersisted = <String, DateTime>{};
  StreamSubscription<BleSighting>? _subscription;

  /// The scan in use while scanning. Held directly because providers may
  /// not be read during disposal.
  SharedScan? _active;
  bool _paused = false;
  bool _disposed = false;

  bool get _scanning => _active != null;

  void sync({
    required List<TaggitDevice> devices,
    required BleAvailability availability,
  }) {
    if (_disposed) return;
    final shouldScan =
        !_paused &&
        devices.isNotEmpty &&
        availability == BleAvailability.poweredOn;
    if (shouldScan && !_scanning) {
      _start();
    } else if (!shouldScan && _scanning) {
      _stop();
    }
  }

  void setPaused({required bool paused}) => _paused = paused;

  void _start() {
    final scan = _ref.read(sharedScanProvider);
    _active = scan;
    _subscription = scan.sightings.listen(_onSighting);
    unawaited(
      scan.acquire(this).catchError((Object e, StackTrace st) {
        AppLogger.error(
          'BLE scan failed',
          tag: 'ble',
          error: e,
          stackTrace: st,
        );
        _stop();
      }),
    );
  }

  void _stop() {
    final scan = _active;
    if (scan == null) return;
    _active = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
    unawaited(
      scan.release(this).catchError((Object e) {
        AppLogger.warning('BLE stop failed', tag: 'ble', error: e);
      }),
    );
  }

  void _onSighting(BleSighting sighting) {
    if (_disposed) return;
    final devices = _ref.read(devicesControllerProvider).value ?? const [];
    for (final device in devices) {
      if (!TagMatcher.matches(device.id, sighting)) continue;
      _ref
          .read(proximityProvider.notifier)
          .record(
            device.id,
            sighting.rssi,
            sighting.seenAt,
            announcedRssiAt1m: TagBroadcast.parse(sighting).rssiAt1m,
          );
      _maybePersist(device.id, sighting.seenAt);
    }
  }

  void _maybePersist(String id, DateTime seenAt) {
    final last = _lastPersisted[id];
    if (last != null && seenAt.difference(last) < persistEvery) return;
    _lastPersisted[id] = seenAt;
    unawaited(_persist(id, seenAt));
  }

  Future<void> _persist(String id, DateTime seenAt) async {
    final location = await _ref.read(locationServiceProvider).currentLocation();
    if (_disposed) return;
    await _ref
        .read(devicesControllerProvider.notifier)
        .recordSighting(id, seenAt: seenAt, location: location);
  }

  void dispose() {
    if (_scanning) _stop();
    _disposed = true;
  }
}

/// Watch this from the screen that should keep scanning alive.
final deviceMonitorProvider = Provider.autoDispose<DeviceMonitor>((ref) {
  final monitor = DeviceMonitor(ref);

  void sync() => monitor.sync(
    devices: ref.read(devicesControllerProvider).value ?? const [],
    availability:
        ref.read(bleAvailabilityProvider).value ?? BleAvailability.unknown,
  );

  ref
    ..listen(devicesControllerProvider, (_, _) => sync())
    ..listen(bleAvailabilityProvider, (_, _) => sync());

  final lifecycle = AppLifecycleListener(
    onStateChange: (state) {
      monitor.setPaused(paused: state != AppLifecycleState.resumed);
      sync();
    },
  );

  ref.onDispose(() {
    lifecycle.dispose();
    monitor.dispose();
  });

  sync();
  return monitor;
});
