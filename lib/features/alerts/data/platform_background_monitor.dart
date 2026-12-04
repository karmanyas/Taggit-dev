import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/features/alerts/domain/background_monitor.dart';

/// Talks to `BackgroundMonitorChannel` in
/// android/app/src/main/kotlin/com/taggit/taggit/monitor/.
class AndroidBackgroundMonitor implements BackgroundMonitor {
  const AndroidBackgroundMonitor([this._channel = channel]);

  static const channel = MethodChannel('com.taggit.taggit/background_monitor');

  final MethodChannel _channel;

  @override
  bool get isSupported => true;

  @override
  Future<void> start(MonitorSetup setup) async {
    try {
      await _channel.invokeMethod<void>('start', jsonEncode(setup.toJson()));
    } on PlatformException catch (e) {
      throw BackgroundMonitorException(
        e.code == 'missing_permission'
            ? BackgroundMonitorError.missingPermission
            : BackgroundMonitorError.failed,
        e.message,
      );
    }
  }

  @override
  Future<void> stop() => _channel.invokeMethod<void>('stop');

  @override
  Future<void> suspendTag(String tagId, Duration duration) =>
      _channel.invokeMethod<void>('suspendTag', {
        'id': tagId,
        'seconds': duration.inSeconds,
      });

  @override
  Future<List<BackgroundSighting>> takeSightings() async {
    final raw =
        await _channel.invokeListMethod<Map<Object?, Object?>>(
          'takeSightings',
        ) ??
        const [];
    return [
      for (final s in raw)
        BackgroundSighting(
          id: s['id']! as String,
          seenAt: DateTime.fromMillisecondsSinceEpoch(
            s['seenAt']! as int,
            isUtc: true,
          ),
          location: switch ((s['latitude'], s['longitude'])) {
            (final double lat, final double lng) => GeoPoint(lat, lng),
            _ => null,
          },
        ),
    ];
  }
}

/// Platforms without background monitoring (iOS for now).
class UnsupportedBackgroundMonitor implements BackgroundMonitor {
  const UnsupportedBackgroundMonitor();

  @override
  bool get isSupported => false;

  @override
  Future<void> start(MonitorSetup setup) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<List<BackgroundSighting>> takeSightings() async => const [];

  @override
  Future<void> suspendTag(String tagId, Duration duration) async {}
}
