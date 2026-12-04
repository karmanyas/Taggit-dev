import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/features/alerts/domain/background_monitor.dart';
import 'package:taggit/features/alerts/presentation/controllers/out_of_range_alerts_controller.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';

import '../../helpers/fake_background_monitor.dart';
import '../../helpers/test_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const keys = TagIdentity(id: 'DC:0D:30:32:71:50');

  late TestHarness h;
  late ProviderContainer container;

  Future<void> settle() => pumpEventQueue(times: 50);

  Future<void> start([TestHarness? harness]) async {
    h = harness ?? TestHarness();
    container = ProviderContainer(overrides: h.overrides);
    addTearDown(container.dispose);
    container.listen(outOfRangeAlertsProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    await settle();
  }

  Future<void> signIn() async {
    await container
        .read(authControllerProvider.notifier)
        .verifyOtp(email: 'jane@taggit.dev', code: '246810');
    await settle();
  }

  Future<void> addKeys() async {
    await container
        .read(devicesControllerProvider.notifier)
        .register(keys, 'Keys');
    await settle();
  }

  OutOfRangeAlertsStatus status() => container.read(outOfRangeAlertsProvider);
  OutOfRangeAlertsController alerts() =>
      container.read(outOfRangeAlertsProvider.notifier);

  test('watches the signed-in user\'s TAGGITs, in their language', () async {
    await start();
    await signIn();
    expect(h.monitor.running, isNull, reason: 'nothing to watch yet');

    await addKeys();

    final setup = h.monitor.running!;
    expect(setup.tags.single.id, keys.id);
    expect(setup.tags.single.alertTitle, 'Keys is out of range');
    expect(setup.text.watchingTitle, 'Watching 1 TAGGIT');
    expect(setup.alertAfter, OutOfRangeAlertsController.alertAfter);
    expect(setup.toJson()['alertAfterSeconds'], 60);
    expect(status(), OutOfRangeAlertsStatus.on);
  });

  test(
    'renaming updates what is watched; sightings do not restart it',
    () async {
      await start();
      await signIn();
      await addKeys();
      final starts = h.monitor.starts;

      await container
          .read(devicesControllerProvider.notifier)
          .recordSighting(keys.id, seenAt: DateTime.now());
      await settle();
      expect(h.monitor.starts, starts);

      await container
          .read(devicesControllerProvider.notifier)
          .rename(keys.id, 'House keys');
      await settle();
      expect(
        h.monitor.running!.tags.single.alertTitle,
        'House keys is out of range',
      );
    },
  );

  test('switching off stops it; switching on starts it again', () async {
    await start();
    await signIn();
    await addKeys();

    await alerts().setEnabled(enabled: false);
    await settle();
    expect(h.monitor.running, isNull);
    expect(status(), OutOfRangeAlertsStatus.off);

    await alerts().setEnabled(enabled: true);
    await settle();
    expect(h.monitor.running, isNotNull);
    expect(status(), OutOfRangeAlertsStatus.on);
  });

  test('stays off across restarts once switched off', () async {
    await start();
    await signIn();
    await addKeys();
    await alerts().setEnabled(enabled: false);
    await settle();

    final restarted = ProviderContainer(overrides: h.overrides);
    addTearDown(restarted.dispose);
    restarted.listen(outOfRangeAlertsProvider, (_, _) {});
    await settle();
    expect(
      restarted.read(outOfRangeAlertsProvider),
      OutOfRangeAlertsStatus.off,
    );
  });

  test(
    'without permissions it doesn\'t run, and asks when switched on',
    () async {
      await start();
      h.permissions.grant = false;
      await signIn();
      await addKeys();
      expect(status(), OutOfRangeAlertsStatus.needsPermission);
      expect(h.monitor.running, isNull);

      h.permissions.requested.clear();
      await alerts().setEnabled(enabled: true);
      await settle();
      expect(
        h.permissions.requested,
        OutOfRangeAlertsController.requiredPermissions,
      );
      expect(h.permissions.requested, contains(AppPermission.notifications));
    },
  );

  test('a permission refused by the platform shows as needed', () async {
    await start();
    h.monitor.failWith = BackgroundMonitorError.missingPermission;
    await signIn();
    await addKeys();
    expect(status(), OutOfRangeAlertsStatus.needsPermission);
  });

  test('signing out stops it', () async {
    await start();
    await signIn();
    await addKeys();

    await container.read(authControllerProvider.notifier).signOut();
    await settle();
    expect(h.monitor.running, isNull);
  });

  test(
    'background sightings reach the TAGGIT list when the app returns',
    () async {
      await start();
      await signIn();
      await addKeys();
      final seenAt = DateTime.utc(2026, 12, 4, 9, 30);
      h.monitor.pending.addAll([
        BackgroundSighting(
          id: keys.id,
          seenAt: seenAt,
          location: const GeoPoint(17.44, 78.35),
        ),
        // Not one of this user's TAGGITs.
        BackgroundSighting(id: 'AA:AA:AA:AA:AA:AA', seenAt: seenAt),
      ]);

      alerts().onAppResumed();
      await settle();

      final device = container.read(devicesControllerProvider).value!.single;
      expect(device.lastSeenAt, seenAt);
      expect(device.lastLocation, const GeoPoint(17.44, 78.35));
      expect(h.monitor.pending, isEmpty);
    },
  );

  test('where it isn\'t supported, it never starts', () async {
    await start(
      TestHarness(monitor: FakeBackgroundMonitor(isSupported: false)),
    );
    await signIn();
    await addKeys();
    expect(status(), OutOfRangeAlertsStatus.unsupported);
    expect(h.monitor.starts, 0);
  });
}
