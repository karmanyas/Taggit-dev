import 'dart:async';

import 'package:taggit/features/devices/data/ble/shared_scan.dart';
import 'package:taggit/features/devices/domain/proximity.dart';

/// Measures what this phone hears from a TAGGIT held at a known distance.
class DistanceCalibrator {
  DistanceCalibrator(this._scan);

  final SharedScan _scan;

  /// Fewer readings than this aren't trusted.
  static const minimumSamples = 8;

  /// Listens to [tagId] for [duration]. [onSample] gets the running count.
  /// Returns the median RSSI, or null with fewer than [minimumSamples].
  Future<double?> measure(
    String tagId, {
    Duration duration = const Duration(seconds: 15),
    void Function(int count)? onSample,
  }) async {
    final samples = <int>[];
    final subscription = _scan.sightings.listen((sighting) {
      if (!TagMatcher.matches(tagId, sighting)) return;
      samples.add(sighting.rssi);
      onSample?.call(samples.length);
    });
    final lease = Object();
    try {
      await _scan.acquire(lease);
      await Future<void>.delayed(duration);
    } finally {
      await subscription.cancel();
      await _scan.release(lease);
    }
    return samples.length < minimumSamples ? null : Proximity.median(samples);
  }
}
