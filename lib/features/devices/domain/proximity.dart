import 'dart:math' as math;
import 'dart:typed_data';

import 'package:taggit/features/devices/domain/qr_payload_parser.dart';

/// One Bluetooth advertisement heard by the phone.
final class BleSighting {
  const BleSighting({
    required this.deviceId,
    required this.rssi,
    required this.seenAt,
    this.name,
    this.manufacturerData = const [],
    this.serviceData = const {},
  });

  /// Platform identifier: the MAC address on Android, a per-phone UUID on iOS.
  final String deviceId;
  final int rssi;
  final DateTime seenAt;
  final String? name;
  final List<Uint8List> manufacturerData;

  /// Service data by full lower-case 128-bit service UUID. TAGGIT hardware
  /// (MOKO BeaconX Pro) sends its own address, calibration and battery here,
  /// in its `0xFEAB` info frame (see [TagBroadcast]).
  final Map<String, Uint8List> serviceData;
}

/// What a tag announces about itself in its advertisements.
final class TagBroadcast {
  const TagBroadcast({this.rssiAt1m, this.batteryMillivolts});

  /// The signal strength the tag says a receiver sees at 1 m.
  final int? rssiAt1m;

  /// Battery voltage, from TAGGIT hardware's info frame.
  final int? batteryMillivolts;

  static const mokoInfoService = '0000feab-0000-1000-8000-00805f9b34fb';
  static const eddystoneService = '0000feaa-0000-1000-8000-00805f9b34fb';

  /// Reads (in order of preference) TAGGIT hardware's MOKO info frame
  /// (`0x40`), an Eddystone UID/URL frame, or an iBeacon.
  static TagBroadcast parse(BleSighting sighting) {
    final moko = sighting.serviceData[mokoInfoService];
    if (moko != null && moko.length >= 5 && moko[0] == 0x40) {
      // 40 | ranging | interval/100 ms | battery mV (2 bytes) | ... | MAC
      // MOKO calls the ranging byte "RSSI@0m", but TAGGITs send -65 dBm with
      // a 0 dBm radio: a 1 m figure. A real 0 m (Eddystone) figure is
      // ~40 dB higher, so values from -45 up are converted.
      final ranging = _signed(moko[1]);
      return TagBroadcast(
        rssiAt1m: _plausible(ranging >= -45 ? ranging - 41 : ranging),
        batteryMillivolts: (moko[3] << 8) | moko[4],
      );
    }
    final eddystone = sighting.serviceData[eddystoneService];
    if (eddystone != null &&
        eddystone.length >= 2 &&
        (eddystone[0] == 0x00 || eddystone[0] == 0x10)) {
      // Eddystone: calibrated Tx power at 0 m = RSSI at 1 m + 41 dB.
      return TagBroadcast(rssiAt1m: _plausible(_signed(eddystone[1]) - 41));
    }
    for (final payload in sighting.manufacturerData) {
      // iBeacon (Apple): 02 15 | UUID (16) | major (2) | minor (2) | RSSI@1m
      if (payload.length >= 23 && payload[0] == 0x02 && payload[1] == 0x15) {
        return TagBroadcast(rssiAt1m: _plausible(_signed(payload[22])));
      }
    }
    return const TagBroadcast();
  }

  static int _signed(int byte) => byte > 127 ? byte - 256 : byte;

  static int? _plausible(int rssi) => rssi >= -100 && rssi <= -30 ? rssi : null;
}

/// Steadies a noisy RSSI stream. The median of the last few seconds drops
/// the spikes (a hand over the tag, a reflection, a pocket); a light
/// exponential average on top keeps the figure from jumping.
final class RssiFilter {
  RssiFilter({
    this.window = const Duration(seconds: 6),
    this.maxSamples = 9,
    this.smoothing = 0.35,
  });

  final Duration window;
  final int maxSamples;
  final double smoothing;
  final _samples = <(DateTime, int)>[];
  double? _value;

  double? get value => _value;

  /// Adds a reading and returns the filtered RSSI.
  double add(int rssi, DateTime at) {
    _samples
      ..add((at, rssi))
      ..removeWhere((s) => at.difference(s.$1) > window);
    while (_samples.length > maxSamples) {
      _samples.removeAt(0);
    }
    final median = Proximity.median([for (final s in _samples) s.$2]);
    final previous = _value;
    return _value = previous == null
        ? median
        : previous + smoothing * (median - previous);
  }
}

/// Live proximity of a registered TAGGIT.
final class DeviceProximity {
  const DeviceProximity({
    required this.smoothedRssi,
    required this.distanceMeters,
    required this.seenAt,
  });

  final double smoothedRssi;
  final double distanceMeters;
  final DateTime seenAt;

  bool isNearbyAt(DateTime now) =>
      now.difference(seenAt) <= Proximity.nearbyWindow;
}

/// Signal-strength maths. Tune the constants against the real hardware.
abstract final class Proximity {
  /// RSSI at 1 m when neither this phone's calibration nor the tag's own
  /// figure is known. TAGGITs announce theirs (-65 dBm), and calibrating
  /// on the phone beats both.
  static const txPowerAt1m = -59;

  /// 2.0 = free space; 2.5–4 indoors.
  static const pathLossExponent = 2.0;

  /// A tag not heard for this long is shown as "Not detected".
  static const nearbyWindow = Duration(seconds: 15);

  /// Exponential smoothing factor for RSSI (0..1, higher = more reactive).
  static const smoothing = 0.3;

  /// Log-distance path-loss model.
  static double estimateDistanceMeters(
    num rssi, {
    num txPower = txPowerAt1m,
    double exponent = pathLossExponent,
  }) => math.pow(10, (txPower - rssi) / (10 * exponent)).toDouble();

  static double median(List<num> values) {
    if (values.isEmpty) throw ArgumentError('No values');
    final sorted = [...values]..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle].toDouble()
        : (sorted[middle - 1] + sorted[middle]) / 2;
  }

  static double smooth(double? previous, int sample) => previous == null
      ? sample.toDouble()
      : previous + smoothing * (sample - previous);
}

/// Decides whether a Bluetooth sighting is a given registered tag.
abstract final class TagMatcher {
  /// - Android exposes the hardware address directly as the device id.
  /// - iOS hides it, so the tag must also broadcast its 6 address bytes:
  ///   TAGGIT hardware puts them in its service data; manufacturer data works
  ///   too. Both byte orders are accepted.
  static bool matches(String tagId, BleSighting sighting) {
    if (QrPayloadParser.normalizeAddress(sighting.deviceId) == tagId) {
      return true;
    }
    final payloads = [
      ...sighting.serviceData.values,
      ...sighting.manufacturerData,
    ];
    if (payloads.isEmpty) return false;
    final address = [
      for (final part in tagId.split(':')) int.parse(part, radix: 16),
    ];
    final reversed = address.reversed.toList();
    return payloads.any(
      (payload) => _contains(payload, address) || _contains(payload, reversed),
    );
  }

  static bool _contains(Uint8List haystack, List<int> needle) {
    for (var i = 0; i + needle.length <= haystack.length; i++) {
      var hit = true;
      for (var j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          hit = false;
          break;
        }
      }
      if (hit) return true;
    }
    return false;
  }
}
