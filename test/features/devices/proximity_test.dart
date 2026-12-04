import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/features/devices/domain/proximity.dart';

BleSighting _sighting(String id, {List<Uint8List> data = const []}) =>
    BleSighting(
      deviceId: id,
      rssi: -60,
      seenAt: DateTime(2026),
      manufacturerData: data,
    );

void main() {
  group('Proximity', () {
    test('RSSI equal to the 1 m reference is 1 m', () {
      expect(Proximity.estimateDistanceMeters(-59), closeTo(1.0, 1e-9));
    });

    test('each -20 dB is 10x further in free space', () {
      expect(Proximity.estimateDistanceMeters(-79), closeTo(10.0, 1e-9));
    });

    test('smoothing starts at the first sample, then moves 30% per sample', () {
      final first = Proximity.smooth(null, -70);
      expect(first, -70);
      expect(Proximity.smooth(first, -60), closeTo(-67, 1e-9));
    });

    test('nearby within 15 s of the last sighting', () {
      final p = DeviceProximity(
        smoothedRssi: -60,
        distanceMeters: 1,
        seenAt: DateTime(2026, 1, 1, 12),
      );
      expect(p.isNearbyAt(DateTime(2026, 1, 1, 12, 0, 15)), isTrue);
      expect(p.isNearbyAt(DateTime(2026, 1, 1, 12, 0, 16)), isFalse);
    });
  });

  group('TagMatcher', () {
    const tag = 'E1:FB:F8:CA:8F:82';

    test('matches the Android MAC device id in any case', () {
      expect(TagMatcher.matches(tag, _sighting('e1:fb:f8:ca:8f:82')), isTrue);
    });

    test('does not match a different address', () {
      expect(TagMatcher.matches(tag, _sighting('E1:FB:F8:CA:8F:83')), isFalse);
    });

    test('matches an iOS UUID when manufacturer data embeds the address', () {
      final payload = Uint8List.fromList([
        0x01,
        0xE1,
        0xFB,
        0xF8,
        0xCA,
        0x8F,
        0x82,
      ]);
      expect(
        TagMatcher.matches(
          tag,
          _sighting('6F1C7B32-1D4A-4F7E-9C11-2B5D7E8A9F00', data: [payload]),
        ),
        isTrue,
      );
    });

    test('accepts the address in little-endian byte order', () {
      final payload = Uint8List.fromList([0x82, 0x8F, 0xCA, 0xF8, 0xFB, 0xE1]);
      expect(
        TagMatcher.matches(tag, _sighting('some-uuid', data: [payload])),
        isTrue,
      );
    });

    test(
      'matches TAGGIT hardware by the MOKO info frame in its service data',
      () {
        // Captured from a real TAGGIT (MOKO BeaconX Pro), service 0xFEAB.
        final frame = Uint8List.fromList([
          0x40, 0xBF, 0x0A, 0x0A, 0xC4, 0x00, 0x01, //
          0xE1, 0xFB, 0xF8, 0xCA, 0x8F, 0x82, 0x11, 0x00,
        ]);
        expect(
          TagMatcher.matches(
            tag,
            BleSighting(
              deviceId: '6F1C7B32-1D4A-4F7E-9C11-2B5D7E8A9F00',
              rssi: -70,
              seenAt: DateTime(2026, 12, 4),
              serviceData: {TagBroadcast.mokoInfoService: frame},
            ),
          ),
          isTrue,
        );
      },
    );

    test('an iOS UUID without matching data is not the tag', () {
      expect(
        TagMatcher.matches(
          tag,
          _sighting(
            'some-uuid',
            data: [
              Uint8List.fromList([1, 2, 3]),
            ],
          ),
        ),
        isFalse,
      );
    });
  });
}
