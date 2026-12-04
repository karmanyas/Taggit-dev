import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/storage/key_value_store.dart';
import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/data/ble/shared_scan.dart';
import 'package:taggit/features/devices/data/ble/tag_connector.dart';
import 'package:taggit/features/devices/data/ble/tag_link.dart';
import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:taggit/features/devices/domain/tag_info.dart';

import '../../helpers/test_app.dart';

class _FakeConnector implements TagConnector {
  _FakeConnector(this.info);

  TagInfo info;
  bool fail = false;
  final connectedTo = <String>[];

  @override
  Future<TagInfo> readInfo(String deviceId) async {
    connectedTo.add(deviceId);
    if (fail) throw Exception('GATT error 133');
    return info;
  }
}

void main() {
  const tagId = 'E1:FB:F8:CA:8F:82';
  final info = TagInfo(
    checkedAt: DateTime.utc(2026, 12, 4, 12),
    batteryPercent: 72,
    manufacturer: 'MOKO TECHNOLOGY LTD.',
    model: 'BeaconX Pro (M1-PNDA)',
    firmware: 'BXP-D-M1_V1.1.0',
  );

  late FakeBleScanner scanner;
  late _FakeConnector connector;
  late InMemoryKeyValueStore prefs;
  late BleTagLink link;

  setUp(() {
    scanner = FakeBleScanner();
    connector = _FakeConnector(info);
    prefs = InMemoryKeyValueStore();
    link = BleTagLink(
      scanner: scanner,
      scan: SharedScan(scanner),
      connector: connector,
      store: TagInfoStore(prefs),
      findTimeout: const Duration(milliseconds: 200),
    );
  });

  BleSighting heard(
    String deviceId, {
    Map<String, Uint8List> serviceData = const {},
  }) => BleSighting(
    deviceId: deviceId,
    rssi: -60,
    seenAt: DateTime.now(),
    serviceData: serviceData,
  );

  test('find listens until the tag is heard, then stops scanning', () async {
    final found = link.find(tagId);
    await pumpEventQueue();
    expect(scanner.scanning, isTrue);

    scanner
      ..emit(heard('aa:bb:cc:dd:ee:ff'))
      ..emit(heard('e1:fb:f8:ca:8f:82'));

    expect(await found, 'e1:fb:f8:ca:8f:82');
    expect(scanner.scanning, isFalse);
  });

  test(
    'find returns the iOS id of a tag recognised by its broadcast',
    () async {
      final found = link.find(tagId);
      await pumpEventQueue();
      scanner.emit(
        heard(
          'IOS-UUID',
          serviceData: {
            TagBroadcast.mokoInfoService: Uint8List.fromList([
              0x40, 0xE1, 0xFB, 0xF8, 0xCA, 0x8F, 0x82, //
            ]),
          },
        ),
      );
      expect(await found, 'IOS-UUID');
    },
  );

  test('find gives up quietly when the tag is silent', () async {
    expect(await link.find(tagId), isNull);
    expect(scanner.scanning, isFalse);
  });

  test('find needs Bluetooth on', () async {
    scanner.state = BleAvailability.poweredOff;
    await expectLater(
      link.find(tagId),
      throwsA(
        isA<TagLinkException>().having(
          (e) => e.error,
          'error',
          TagLinkError.bluetoothOff,
        ),
      ),
    );
  });

  test(
    'readInfo connects to the id heard, and remembers what it read',
    () async {
      expect(link.lastInfo(tagId), isNull);

      expect(await link.readInfo(tagId, deviceId: 'e1:fb:f8:ca:8f:82'), info);

      expect(connector.connectedTo, ['e1:fb:f8:ca:8f:82']);
      expect(link.lastInfo(tagId), info);
    },
  );

  test('readInfo reports a failed connection as connectionFailed', () async {
    connector.fail = true;
    await expectLater(
      link.readInfo(tagId, deviceId: 'e1:fb:f8:ca:8f:82'),
      throwsA(
        isA<TagLinkException>().having(
          (e) => e.error,
          'error',
          TagLinkError.connectionFailed,
        ),
      ),
    );
    expect(link.lastInfo(tagId), isNull);
  });

  test('readInfo of a silent tag is notFound', () async {
    await expectLater(
      link.readInfo(tagId),
      throwsA(
        isA<TagLinkException>().having(
          (e) => e.error,
          'error',
          TagLinkError.notFound,
        ),
      ),
    );
  });

  test('the shared scan runs while anyone holds it', () async {
    final scan = SharedScan(scanner);
    final monitor = Object();
    final adding = Object();

    await scan.acquire(monitor);
    await scan.acquire(adding);
    await scan.release(monitor);
    expect(scanner.scanning, isTrue);

    await scan.release(adding);
    expect(scanner.scanning, isFalse);
  });
}
