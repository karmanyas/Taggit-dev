import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/features/devices/presentation/widgets/ble_status_banner.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';
import 'package:taggit/l10n/gen/app_localizations.dart';

import '../../helpers/test_app.dart';

void main() {
  Future<TestHarness> pumpBanner(
    WidgetTester tester, {
    LocationAccess? location,
  }) async {
    final h = TestHarness();
    h.permissions.location = location;
    await tester.pumpWidget(
      ProviderScope(
        overrides: h.overrides,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: BleStatusBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return h;
  }

  testWidgets('hidden when Bluetooth and precise location are fine', (
    tester,
  ) async {
    await pumpBanner(tester, location: LocationAccess.precise);
    expect(find.byKey(const Key('bleBanner')), findsNothing);
  });

  testWidgets('Android with approximate location: asks for precise, then '
      'settings if that didn\'t do it', (tester) async {
    final h = await pumpBanner(tester, location: LocationAccess.approximate);
    expect(find.textContaining('Turn on Precise location'), findsOneWidget);

    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();

    expect(h.permissions.requested, [AppPermission.location]);
    expect(h.permissions.settingsOpened, 1);
  });

  testWidgets('Android without location: asks for it', (tester) async {
    final h = await pumpBanner(tester, location: LocationAccess.none);
    expect(find.textContaining('Allow location'), findsOneWidget);

    // The user allows precise location in the dialog.
    h.permissions.location = LocationAccess.precise;
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();

    expect(h.permissions.settingsOpened, 0);
    expect(find.byKey(const Key('bleBanner')), findsNothing);
  });

  testWidgets('iOS finds tags without location: no banner', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await pumpBanner(tester, location: LocationAccess.approximate);
    expect(find.byKey(const Key('bleBanner')), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });
}
