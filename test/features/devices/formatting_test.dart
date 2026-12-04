import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/features/devices/presentation/formatting.dart';
import 'package:taggit/l10n/gen/app_localizations.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  final now = DateTime(2026, 12, 3, 17, 21);

  String ago(Duration d) => formatLastSeen(l10n, now.subtract(d), now);

  test('last seen', () {
    expect(formatLastSeen(l10n, null, now), 'Never');
    expect(ago(const Duration(seconds: 20)), 'Just now');
    expect(ago(const Duration(minutes: 45)), '45 min ago');
    expect(ago(const Duration(hours: 3, minutes: 5)), '3 h ago');
    expect(ago(const Duration(days: 1, hours: 2)), '1 day ago');
    expect(ago(const Duration(days: 4)), '4 days ago');
    expect(
      l10n.lastSeen(ago(const Duration(minutes: 45))),
      'Last seen: 45 min ago',
    );
  });

  test('distance', () {
    expect(formatDistance(0.04), '0.1 m');
    expect(formatDistance(0.84), '0.8 m');
    expect(formatDistance(2.149), '2.1 m');
    expect(formatDistance(9.96), '10 m');
    expect(formatDistance(12.44), '12 m');
    expect(formatDistance(123.4), '123 m');
  });

  test('device count subtitle', () {
    expect(l10n.myTaggitsCount(1), '1 TAGGIT • Stay connected to what matters');
    expect(
      l10n.myTaggitsCount(2),
      '2 TAGGITs • Stay connected to what matters',
    );
  });
}
