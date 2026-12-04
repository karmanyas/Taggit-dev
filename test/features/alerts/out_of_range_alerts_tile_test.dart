import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/features/alerts/presentation/widgets/out_of_range_alerts_tile.dart';
import 'package:taggit/l10n/gen/app_localizations.dart';

import '../../helpers/fake_background_monitor.dart';
import '../../helpers/test_app.dart';

void main() {
  Future<void> pumpTile(WidgetTester tester, TestHarness h) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: h.overrides,
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: OutOfRangeAlertsTile()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  bool switchValue(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

  testWidgets('is on by default and can be switched off', (tester) async {
    await pumpTile(tester, TestHarness());
    expect(switchValue(tester), isTrue);
    expect(
      find.textContaining('left behind, even with the app closed'),
      findsOneWidget,
    );

    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();

    expect(switchValue(tester), isFalse);
    expect(find.textContaining("You won't be told"), findsOneWidget);
  });

  testWidgets('is disabled where background alerts are unsupported', (
    tester,
  ) async {
    await pumpTile(
      tester,
      TestHarness(monitor: FakeBackgroundMonitor(isSupported: false)),
    );
    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.onChanged, isNull);
    expect(find.text('Not available on this phone yet.'), findsOneWidget);
  });
}
