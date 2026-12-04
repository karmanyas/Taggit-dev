import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/features/devices/data/ble/tag_link.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/tag_info.dart';
import 'package:taggit/features/devices/presentation/widgets/tag_link_sheet.dart';
import 'package:taggit/l10n/gen/app_localizations.dart';

import '../../helpers/test_app.dart';

class _FakeTagLink implements TagLink {
  String? deviceId = 'e1:fb:f8:ca:8f:82';
  TagLinkError? readError;
  TagInfo? stored;
  final finding = <Completer<void>>[];

  @override
  Future<String?> find(String tagId, {Duration? timeout}) async {
    final gate = Completer<void>();
    finding.add(gate);
    await gate.future;
    return deviceId;
  }

  @override
  Future<TagInfo> readInfo(String tagId, {String? deviceId}) async {
    if (readError case final error?) throw TagLinkException(error);
    return stored = TagInfo(
      checkedAt: DateTime.now(),
      batteryPercent: 72,
      model: 'BeaconX Pro (M1-PNDA)',
      manufacturer: 'MOKO TECHNOLOGY LTD.',
      firmware: 'BXP-D-M1_V1.1.0',
    );
  }

  @override
  TagInfo? lastInfo(String tagId) => stored;
}

void main() {
  const tag = TagIdentity(id: 'E1:FB:F8:CA:8F:82', suggestedName: 'Taggit Bag');

  late _FakeTagLink link;
  bool? result;

  Future<void> openSheet(WidgetTester tester) async {
    link = _FakeTagLink();
    result = null;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...TestHarness().overrides,
          tagLinkProvider.overrideWithValue(link),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    result = await showConnectTaggitSheet(context, tag),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> hear(WidgetTester tester) async {
    link.finding.last.complete();
    await tester.pump();
    await tester.pump();
  }

  testWidgets('looks for the tag, connects, and shows its battery', (
    tester,
  ) async {
    await openSheet(tester);
    expect(find.textContaining('Looking for Taggit Bag'), findsOneWidget);
    expect(find.byKey(const Key('tagSheet.addAnyway')), findsOneWidget);

    await hear(tester);

    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('BeaconX Pro (M1-PNDA)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tagSheet.continue')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('a silent tag can be retried or added anyway', (tester) async {
    await openSheet(tester);
    link.deviceId = null;
    await hear(tester);

    expect(find.byKey(const Key('tagSheet.status.notFound')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tagSheet.retry')));
    await tester.pump();
    expect(find.textContaining('Looking for'), findsOneWidget);

    link.deviceId = 'e1:fb:f8:ca:8f:82';
    await hear(tester);
    expect(find.text('Connected'), findsOneWidget);
  });

  testWidgets('heard but not connectable still lets you continue', (
    tester,
  ) async {
    await openSheet(tester);
    link.readError = TagLinkError.connectionFailed;
    await hear(tester);

    expect(
      find.byKey(const Key('tagSheet.status.connectionFailed')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('tagSheet.continue')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('"Add anyway" skips the connection', (tester) async {
    await openSheet(tester);
    await tester.tap(find.byKey(const Key('tagSheet.addAnyway')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    link.finding.last.complete();
  });
}
