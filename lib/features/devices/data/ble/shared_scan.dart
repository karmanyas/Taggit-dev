import 'dart:async';

import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/domain/proximity.dart';

/// One Bluetooth scan shared by everything that needs it (the proximity
/// monitor on My TAGGITs, the connect step when adding a TAGGIT): the radio
/// scans while anyone holds it, and stops when the last one lets go.
///
/// A long scan is restarted every [refreshEvery]: Android 14+ quietly
/// downgrades a scan that has run for 10 minutes to its slowest mode.
class SharedScan {
  SharedScan(this._scanner, {this.refreshEvery = const Duration(minutes: 9)});

  final BleScanner _scanner;
  final Duration refreshEvery;
  final _holders = <Object>{};
  Timer? _refresh;

  /// Start/stop calls run one at a time, in order.
  Future<void> _queue = Future.value();

  Stream<BleSighting> get sightings => _scanner.sightings;

  bool get isScanning => _holders.isNotEmpty;

  /// Starts scanning if [holder] is the first to ask.
  Future<void> acquire(Object holder) {
    if (!_holders.add(holder) || _holders.length > 1) return _queue;
    _refresh = Timer.periodic(refreshEvery, (_) => unawaited(_restart()));
    return _queue = _queue.then((_) => _scanner.startScan());
  }

  /// Stops scanning if [holder] was the last one holding it.
  Future<void> release(Object holder) {
    if (!_holders.remove(holder) || _holders.isNotEmpty) return _queue;
    _refresh?.cancel();
    _refresh = null;
    return _queue = _queue.then((_) => _scanner.stopScan());
  }

  Future<void> _restart() {
    if (_holders.isEmpty) return _queue;
    return _queue = _queue
        .then((_) async {
          if (_holders.isEmpty) return;
          await _scanner.stopScan();
          await _scanner.startScan();
        })
        .catchError((Object _) {});
  }
}
