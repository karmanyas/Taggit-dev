import 'package:taggit/l10n/gen/app_localizations.dart';

/// "Just now", "45 min ago", "3 h ago", "2 days ago", "Never".
String formatLastSeen(AppLocalizations l10n, DateTime? seenAt, DateTime now) {
  if (seenAt == null) return l10n.never;
  final elapsed = now.difference(seenAt);
  if (elapsed.inSeconds < 60) return l10n.justNow;
  if (elapsed.inMinutes < 60) return l10n.minutesAgo(elapsed.inMinutes);
  if (elapsed.inHours < 24) return l10n.hoursAgo(elapsed.inHours);
  return l10n.daysAgo(elapsed.inDays);
}

/// "0.8 m", "2.1 m", "12 m". Bluetooth distance is an estimate, so no
/// more precision than it can carry: tenths up close, whole metres beyond.
String formatDistance(double meters) {
  if (meters < 0.1) return '0.1 m';
  if (meters < 9.95) return '${meters.toStringAsFixed(1)} m';
  return '${meters.round()} m';
}
