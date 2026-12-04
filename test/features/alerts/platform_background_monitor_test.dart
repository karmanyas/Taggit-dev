import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/features/alerts/data/platform_background_monitor.dart';
import 'package:taggit/features/alerts/domain/background_monitor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const monitor = AndroidBackgroundMonitor();
  final calls = <MethodCall>[];
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    calls.clear();
    reply = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidBackgroundMonitor.channel, (
          call,
        ) async {
          calls.add(call);
          return reply(call);
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(AndroidBackgroundMonitor.channel, null),
  );

  const setup = MonitorSetup(
    tags: [
      WatchedTag(
        id: 'DC:0D:30:32:71:50',
        name: 'Keys',
        alertTitle: 'Keys is out of range',
      ),
    ],
    alertAfter: Duration(minutes: 1),
    text: MonitorText(
      monitorChannel: 'Monitoring',
      alertsChannel: 'Out-of-range alerts',
      watchingTitle: 'Watching 1 TAGGIT',
      watchingBody: 'body',
      bluetoothOff: 'off',
      alertBody: 'alert',
      showLocation: 'Show last location',
      pausedTitle: 'paused',
      pausedBody: 'open',
    ),
  );

  test('start sends the setup as the JSON MonitorConfig.parse reads', () async {
    await monitor.start(setup);

    expect(calls.single.method, 'start');
    final json =
        jsonDecode(calls.single.arguments as String) as Map<String, Object?>;
    expect(json['alertAfterSeconds'], 60);
    expect(json['simulate'], false);
    expect((json['tags']! as List).single, {
      'id': 'DC:0D:30:32:71:50',
      'name': 'Keys',
      'alertTitle': 'Keys is out of range',
    });
    expect(
      (json['text']! as Map).keys,
      containsAll(['pausedTitle', 'alertBody']),
    );
  });

  test('a missing permission is reported as such', () async {
    reply = (_) => throw PlatformException(code: 'missing_permission');
    await expectLater(
      monitor.start(setup),
      throwsA(
        isA<BackgroundMonitorException>().having(
          (e) => e.error,
          'error',
          BackgroundMonitorError.missingPermission,
        ),
      ),
    );
  });

  test('takeSightings reads times as UTC and location when present', () async {
    reply = (_) => [
      {
        'id': 'DC:0D:30:32:71:50',
        'seenAt': 1796380200000,
        'latitude': 17.44,
        'longitude': 78.35,
      },
      {'id': 'AA:BB:CC:DD:EE:FF', 'seenAt': 1796380100000},
    ];

    final sightings = await monitor.takeSightings();

    expect(
      sightings.first.seenAt,
      DateTime.fromMillisecondsSinceEpoch(1796380200000, isUtc: true),
    );
    expect(sightings.first.location, const GeoPoint(17.44, 78.35));
    expect(sightings.last.location, isNull);
  });
}
