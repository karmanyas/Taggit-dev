import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/features/devices/data/ble/distance_calibrator.dart';
import 'package:taggit/features/devices/data/ble/shared_scan.dart';
import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:taggit/features/devices/presentation/controllers/distance_calibration_controller.dart';
import 'package:taggit/features/devices/presentation/controllers/proximity_controller.dart';

import '../../helpers/test_app.dart';

/// The info frame a real TAGGIT (MOKO BeaconX Pro) sends, service 0xFEAB:
/// ranging -65 dBm, interval 1 s, battery 2756 mV, its MAC, version.
final _realFrame = Uint8List.fromList([
  0x40, 0xBF, 0x0A, 0x0A, 0xC4, 0x00, 0x01, //
  0xE1, 0xFB, 0xF8, 0xCA, 0x8F, 0x82, 0x11, 0x00,
]);

BleSighting _sighting({
  Map<String, Uint8List> serviceData = const {},
  List<Uint8List> manufacturerData = const [],
  int rssi = -70,
}) => BleSighting(
  deviceId: 'e1:fb:f8:ca:8f:82',
  rssi: rssi,
  seenAt: DateTime(2026, 12, 4),
  serviceData: serviceData,
  manufacturerData: manufacturerData,
);

void main() {
  group('TagBroadcast', () {
    test("reads a TAGGIT's own calibration and battery", () {
      final broadcast = TagBroadcast.parse(
        _sighting(serviceData: {TagBroadcast.mokoInfoService: _realFrame}),
      );
      expect(broadcast.rssiAt1m, -65);
      expect(broadcast.batteryMillivolts, 2756);
    });

    test('a 0 m (Eddystone-style) figure is converted to 1 m', () {
      final frame = Uint8List.fromList([0x40, 0xEC, 0x0A, 0x0B, 0xB8]); // -20
      expect(
        TagBroadcast.parse(
          _sighting(serviceData: {TagBroadcast.mokoInfoService: frame}),
        ).rssiAt1m,
        -61,
      );
    });

    test('Eddystone UID frames give their 0 m power minus 41 dB', () {
      final uid = Uint8List.fromList([0x00, 0xEE, ...List.filled(16, 0)]);
      expect(
        TagBroadcast.parse(
          _sighting(serviceData: {TagBroadcast.eddystoneService: uid}),
        ).rssiAt1m,
        -18 - 41,
      );
    });

    test('iBeacon gives its measured power at 1 m', () {
      final ibeacon = Uint8List.fromList([
        0x02, 0x15, ...List.filled(20, 0), 0xC5, // -59
      ]);
      expect(
        TagBroadcast.parse(_sighting(manufacturerData: [ibeacon])).rssiAt1m,
        -59,
      );
    });

    test('nothing announced, or nonsense, is null', () {
      expect(TagBroadcast.parse(_sighting()).rssiAt1m, isNull);
      final silly = Uint8List.fromList([0x40, 0x81, 0x0A, 0x0A, 0xC4]); // -127
      expect(
        TagBroadcast.parse(
          _sighting(serviceData: {TagBroadcast.mokoInfoService: silly}),
        ).rssiAt1m,
        isNull,
      );
    });
  });

  group('RssiFilter', () {
    test('a single spike does not move the reading', () {
      final filter = RssiFilter();
      final start = DateTime(2026, 12, 4, 12);
      double? last;
      for (final (i, rssi) in [-65, -66, -64, -95, -65, -66].indexed) {
        last = filter.add(rssi, start.add(Duration(seconds: i)));
      }
      expect(last, closeTo(-65.3, 0.6));
    });

    test('old readings drop out of the window', () {
      final filter = RssiFilter(smoothing: 1);
      final start = DateTime(2026, 12, 4, 12);
      filter
        ..add(-80, start)
        ..add(-80, start.add(const Duration(seconds: 1)));
      final now = filter.add(-60, start.add(const Duration(seconds: 20)));
      expect(now, -60);
    });
  });

  group('distance', () {
    late ProviderContainer container;
    late TestHarness h;

    setUp(() {
      h = TestHarness();
      container = ProviderContainer(overrides: h.overrides);
      addTearDown(container.dispose);
    });

    ProximityController proximity() =>
        container.read(proximityProvider.notifier);
    double distance() =>
        container.read(proximityProvider)['E1:FB:F8:CA:8F:82']!.distanceMeters;

    void hear(int rssi, {int? announced, int second = 0}) => proximity().record(
      'E1:FB:F8:CA:8F:82',
      rssi,
      DateTime(2026, 12, 4, 12, 0, second),
      announcedRssiAt1m: announced,
    );

    test('without any calibration, -59 dBm is 1 m', () {
      hear(-59);
      expect(distance(), closeTo(1, 0.001));
    });

    test("the tag's own figure is used: -65 dBm is then 1 m", () {
      hear(-65, announced: -65);
      expect(distance(), closeTo(1, 0.001));
    });

    test("this phone's calibration wins and applies at once", () async {
      hear(-70, announced: -65);
      expect(distance(), closeTo(1.78, 0.01));

      await container
          .read(distanceCalibrationProvider.notifier)
          .save('E1:FB:F8:CA:8F:82', -70);
      expect(distance(), closeTo(1, 0.001));

      await container
          .read(distanceCalibrationProvider.notifier)
          .reset('E1:FB:F8:CA:8F:82');
      expect(distance(), closeTo(1.78, 0.01));
    });

    test('the calibration is kept across restarts', () async {
      await container
          .read(distanceCalibrationProvider.notifier)
          .save('E1:FB:F8:CA:8F:82', -68.5);

      final restarted = ProviderContainer(overrides: h.overrides);
      addTearDown(restarted.dispose);
      expect(restarted.read(distanceCalibrationProvider), {
        'E1:FB:F8:CA:8F:82': -68.5,
      });
    });
  });

  group('DistanceCalibrator', () {
    test('takes the median of what it hears from that tag only', () async {
      final scanner = FakeBleScanner();
      final calibrator = DistanceCalibrator(SharedScan(scanner));
      final counts = <int>[];

      final result = calibrator.measure(
        'E1:FB:F8:CA:8F:82',
        duration: const Duration(milliseconds: 100),
        onSample: counts.add,
      );
      await pumpEventQueue();
      for (final rssi in [-68, -69, -67, -90, -68, -70, -68, -66, -69]) {
        scanner.emit(_sighting(rssi: rssi));
      }
      scanner.emit(
        BleSighting(
          deviceId: 'aa:bb:cc:dd:ee:ff',
          rssi: -40,
          seenAt: DateTime(2026),
        ),
      );

      expect(await result, -68);
      expect(counts.last, 9);
      expect(scanner.scanning, isFalse);
    });

    test('too few readings are not trusted', () async {
      final scanner = FakeBleScanner();
      final result = DistanceCalibrator(SharedScan(scanner)).measure(
        'E1:FB:F8:CA:8F:82',
        duration: const Duration(milliseconds: 50),
      );
      await pumpEventQueue();
      scanner.emit(_sighting(rssi: -68));
      expect(await result, isNull);
    });
  });
}
