import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/proximity.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';

import '../helpers/test_app.dart';

bool _enabled(WidgetTester tester, String key) =>
    tester
        .widget<FilledButton>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(FilledButton),
          ),
        )
        .onPressed !=
    null;

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('login.email')),
    'jane@taggit.dev',
  );
  await tester.pump();
  await tester.tap(find.byKey(const Key('login.continue')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('login.code')), '123456');
  await tester.pump();
  await tester.tap(find.byKey(const Key('login.verify')));
  await tester.pumpAndSettle();
}

Future<void> _allowPermissions(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('permissions.allow')));
  await tester.tap(find.byKey(const Key('permissions.allow')));
}

void main() {
  testWidgets('email code sign-in, permissions, then empty My TAGGITs', (
    tester,
  ) async {
    final h = await pumpTaggitApp(tester);

    // Login: Continue stays disabled until the email is valid.
    expect(find.text('Track what counts.'), findsOneWidget);
    expect(_enabled(tester, 'login.continue'), isFalse);
    await tester.enterText(find.byKey(const Key('login.email')), 'jane@');
    await tester.pump();
    expect(_enabled(tester, 'login.continue'), isFalse);
    await tester.enterText(
      find.byKey(const Key('login.email')),
      'jane@taggit.dev',
    );
    await tester.pump();
    expect(_enabled(tester, 'login.continue'), isTrue);

    // Code step.
    await tester.tap(find.byKey(const Key('login.continue')));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('jane@taggit.dev'), findsOneWidget);
    expect(_enabled(tester, 'login.verify'), isFalse);

    // A wrong code is rejected and we stay on the code step.
    await tester.enterText(find.byKey(const Key('login.code')), '000000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('login.verify')));
    await tester.pumpAndSettle();
    expect(find.textContaining('code is incorrect'), findsOneWidget);
    expect(find.text('Check your email'), findsOneWidget);

    // The right code signs in -> permissions screen.
    await tester.enterText(find.byKey(const Key('login.code')), '123456');
    await tester.pump();
    await tester.tap(find.byKey(const Key('login.verify')));
    await tester.pumpAndSettle();
    expect(find.text('Permissions'), findsOneWidget);
    expect(find.text('Bluetooth'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);

    // Allow permissions -> OS prompts in design order -> My TAGGITs.
    await tester.ensureVisible(find.byKey(const Key('permissions.allow')));
    await tester.tap(find.byKey(const Key('permissions.allow')));
    await tester.pumpAndSettle();
    expect(h.permissions.requested, [
      AppPermission.location,
      AppPermission.camera,
      AppPermission.bluetooth,
      AppPermission.notifications,
    ]);
    expect(find.text('My TAGGITs'), findsOneWidget);
    expect(find.text('Your TAGGITs will appear here'), findsOneWidget);
    expect(find.text('Add your first TAGGIT'), findsOneWidget);
  });

  testWidgets('"Change email address" returns to the email step', (
    tester,
  ) async {
    await pumpTaggitApp(tester);
    await tester.enterText(
      find.byKey(const Key('login.email')),
      'jane@taggit.dev',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('login.continue')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('login.changeEmail')));
    await tester.pumpAndSettle();

    expect(find.text('Check your email'), findsNothing);
    expect(find.byKey(const Key('login.email')), findsOneWidget);
  });

  testWidgets('registered TAGGIT goes Nearby when its signal is heard', (
    tester,
  ) async {
    final h = await pumpTaggitApp(tester);
    await _signIn(tester);
    await _allowPermissions(tester);
    await tester.pumpAndSettle();

    // Register a tag (the scanner screen needs a real camera). Widget tests
    // run on fake time, so pump frames before awaiting the result.
    final registering = containerOf(tester)
        .read(devicesControllerProvider.notifier)
        .register(const TagIdentity(id: 'E1:FB:F8:CA:8F:82'), 'Taggit bag');
    await tester.pumpAndSettle();
    expect((await registering).isOk, isTrue);
    await tester.pumpAndSettle();

    expect(find.text('TAGGIT BAG'), findsOneWidget);
    expect(find.text('Not detected'), findsOneWidget);
    expect(
      find.text('1 TAGGIT • Stay connected to what matters'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home.addFab')), findsOneWidget);
    expect(h.ble.scanning, isTrue);

    // Android reports the MAC as the device id; -59 dBm ≈ 1 m.
    h.ble.emit(
      BleSighting(
        deviceId: 'e1:fb:f8:ca:8f:82',
        rssi: -59,
        seenAt: DateTime.now(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nearby'), findsOneWidget);
    expect(find.text('1.0 m'), findsOneWidget);
    expect(find.text('Last seen: Just now'), findsOneWidget);
  });

  testWidgets('sign out from the account screen returns to login', (
    tester,
  ) async {
    await pumpTaggitApp(tester);
    await _signIn(tester);
    await _allowPermissions(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home.account')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings.signOut')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login.email')), findsOneWidget);
  });
}
