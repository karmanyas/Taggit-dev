import 'dart:async';
import 'dart:convert';

import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/data/ble/shared_scan.dart';
import 'package:taggit/features/devices/data/ble/tag_connector.dart';
import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:taggit/features/devices/domain/tag_info.dart';

enum TagLinkError {
  /// Bluetooth is off or not allowed.
  bluetoothOff,

  /// The tag wasn't heard: switched off, flat, or out of range.
  notFound,

  /// Heard, but the connection or the reads failed.
  connectionFailed,
}

final class TagLinkException implements Exception {
  const TagLinkException(this.error);

  final TagLinkError error;

  @override
  String toString() => 'TagLinkException($error)';
}

/// Finds a TAGGIT by radio and reads what it reports over a short
/// connection. TAGGITs are beacons: they're watched by listening, and only
/// connected to for a moment, since a connected beacon stops advertising.
abstract interface class TagLink {
  /// Listens up to [timeout] for the tag. Returns the platform's id for it
  /// (needed to connect; on iOS it isn't the MAC), or null if not heard.
  /// Throws [TagLinkException] when Bluetooth is off.
  Future<String?> find(String tagId, {Duration? timeout});

  /// Connects briefly, reads battery and model, and remembers them (see
  /// [lastInfo]). Finds the tag first unless [deviceId] is given. Throws
  /// [TagLinkException].
  Future<TagInfo> readInfo(String tagId, {String? deviceId});

  /// What the tag reported last time, if it ever connected.
  TagInfo? lastInfo(String tagId);
}

/// Remembers each tag's last [TagInfo] on the phone.
class TagInfoStore {
  const TagInfoStore(this._store);

  final KeyValueStore _store;

  TagInfo? read(String tagId) {
    final raw = _store.getString(PrefKeys.tagInfo(tagId));
    if (raw == null) return null;
    try {
      return TagInfo.fromJson(jsonDecode(raw) as Map<String, Object?>);
    } on Object {
      return null;
    }
  }

  Future<void> save(String tagId, TagInfo info) =>
      _store.setString(PrefKeys.tagInfo(tagId), jsonEncode(info.toJson()));
}

class BleTagLink implements TagLink {
  BleTagLink({
    required this._scanner,
    required this._scan,
    required this._connector,
    required this._store,
    this.findTimeout = const Duration(seconds: 20),
    this.beforeConnect,
  });

  final BleScanner _scanner;
  final SharedScan _scan;
  final TagConnector _connector;
  final TagInfoStore _store;
  final Duration findTimeout;

  /// Called with the tag's id just before connecting: a connected TAGGIT
  /// stops advertising, so the background monitor must not take that
  /// silence for the tag being left behind.
  final Future<void> Function(String tagId)? beforeConnect;

  @override
  Future<String?> find(String tagId, {Duration? timeout}) async {
    if (await _scanner.availability() != BleAvailability.poweredOn) {
      throw const TagLinkException(TagLinkError.bluetoothOff);
    }
    final heard = Completer<String>();
    final subscription = _scan.sightings.listen((sighting) {
      if (!heard.isCompleted && TagMatcher.matches(tagId, sighting)) {
        heard.complete(sighting.deviceId);
      }
    });
    final lease = Object();
    try {
      await _scan.acquire(lease);
      return await heard.future.timeout(timeout ?? findTimeout);
    } on TimeoutException {
      return null;
    } finally {
      await subscription.cancel();
      await _scan.release(lease);
    }
  }

  @override
  Future<TagInfo> readInfo(String tagId, {String? deviceId}) async {
    final id = deviceId ?? await find(tagId);
    if (id == null) throw const TagLinkException(TagLinkError.notFound);
    final TagInfo info;
    try {
      await beforeConnect?.call(tagId).catchError((Object _) {});
      info = await _connector.readInfo(id);
    } on Object catch (e) {
      AppLogger.warning('Connecting to $tagId failed', tag: 'ble', error: e);
      throw const TagLinkException(TagLinkError.connectionFailed);
    }
    await _store.save(tagId, info);
    return info;
  }

  @override
  TagInfo? lastInfo(String tagId) => _store.read(tagId);
}

/// For emulators and demos (`USE_SIMULATED_BLE=true`): every tag is "heard"
/// after a moment and answers like TAGGIT hardware.
class SimulatedTagLink implements TagLink {
  SimulatedTagLink(
    this._store, {
    this._connector = const SimulatedTagConnector(),
    this.delay = const Duration(milliseconds: 1200),
  });

  final TagInfoStore _store;
  final TagConnector _connector;
  final Duration delay;

  @override
  Future<String?> find(String tagId, {Duration? timeout}) async {
    await Future<void>.delayed(delay);
    return tagId;
  }

  @override
  Future<TagInfo> readInfo(String tagId, {String? deviceId}) async {
    final info = await _connector.readInfo(deviceId ?? tagId);
    await _store.save(tagId, info);
    return info;
  }

  @override
  TagInfo? lastInfo(String tagId) => _store.read(tagId);
}
