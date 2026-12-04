import 'package:taggit/core/location/location_service.dart';

/// A TAGGIT for the background monitor to watch.
final class WatchedTag {
  const WatchedTag({
    required this.id,
    required this.name,
    required this.alertTitle,
  });

  final String id;
  final String name;

  /// "Keys is out of range", localised here because the monitor shows it
  /// without Flutter running.
  final String alertTitle;

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'alertTitle': alertTitle,
  };
}

/// Notification text, localised by the app. The monitor stores it so it can
/// keep running with the app closed.
final class MonitorText {
  const MonitorText({
    required this.monitorChannel,
    required this.alertsChannel,
    required this.watchingTitle,
    required this.watchingBody,
    required this.bluetoothOff,
    required this.alertBody,
    required this.showLocation,
    required this.pausedTitle,
    required this.pausedBody,
  });

  /// Android notification channel names, shown in the system settings.
  final String monitorChannel;
  final String alertsChannel;

  /// The ongoing notification while watching ("Watching 2 TAGGITs").
  final String watchingTitle;
  final String watchingBody;

  /// The ongoing notification's text while Bluetooth is off.
  final String bluetoothOff;

  /// The alert's text, under the per-tag [WatchedTag.alertTitle].
  final String alertBody;

  /// The alert's button to the place the phone last heard the tag.
  final String showLocation;

  /// Shown when monitoring stopped without the app (reboot, update) and needs
  /// the app opened to start again.
  final String pausedTitle;
  final String pausedBody;

  Map<String, Object> toJson() => {
    'monitorChannel': monitorChannel,
    'alertsChannel': alertsChannel,
    'watchingTitle': watchingTitle,
    'watchingBody': watchingBody,
    'bluetoothOff': bluetoothOff,
    'alertBody': alertBody,
    'showLocation': showLocation,
    'pausedTitle': pausedTitle,
    'pausedBody': pausedBody,
  };
}

/// Everything the platform's background monitor runs with.
final class MonitorSetup {
  const MonitorSetup({
    required this.tags,
    required this.alertAfter,
    required this.text,
    this.simulate = false,
  });

  final List<WatchedTag> tags;

  /// How long a tag that was heard must go unheard to count as out of range.
  final Duration alertAfter;

  final MonitorText text;

  /// Fake sightings instead of Bluetooth, for emulators (`USE_SIMULATED_BLE`).
  final bool simulate;

  /// Read by `MonitorConfig.parse` in
  /// android/app/src/main/kotlin/com/taggit/taggit/monitor/MonitorConfig.kt.
  Map<String, Object> toJson() => {
    'tags': [for (final tag in tags) tag.toJson()],
    'alertAfterSeconds': alertAfter.inSeconds,
    'simulate': simulate,
    'text': text.toJson(),
  };
}

/// A sighting the monitor recorded while the app wasn't running.
final class BackgroundSighting {
  const BackgroundSighting({
    required this.id,
    required this.seenAt,
    this.location,
  });

  final String id;
  final DateTime seenAt;

  /// Where the phone was, when location was available.
  final GeoPoint? location;
}

enum BackgroundMonitorError {
  /// Bluetooth ("Nearby devices") or precise location isn't granted.
  missingPermission,

  /// Anything else, e.g. Android refusing to start it while the app is in
  /// the background. The next sync tries again.
  failed,
}

final class BackgroundMonitorException implements Exception {
  const BackgroundMonitorException(this.error, [this.message]);

  final BackgroundMonitorError error;
  final String? message;

  @override
  String toString() => 'BackgroundMonitorException($error, $message)';
}

/// Watches TAGGITs while the app is in the background or closed, and posts an
/// out-of-range alert when one stops being heard.
///
/// Android: a foreground service, android/app/src/main/kotlin/com/taggit/
/// taggit/monitor/. iOS isn't supported yet (see docs/ARCHITECTURE.md).
abstract interface class BackgroundMonitor {
  bool get isSupported;

  /// Starts monitoring, or updates what is watched. Throws
  /// [BackgroundMonitorException].
  Future<void> start(MonitorSetup setup);

  /// Stops monitoring and forgets the setup and any sightings not yet taken.
  Future<void> stop();

  /// The sightings recorded since the last call, the newest per tag.
  Future<List<BackgroundSighting>> takeSightings();

  /// Ignores [tagId]'s silence for [duration]: the app is connecting to it or
  /// calibrating it, and a connected TAGGIT stops advertising.
  Future<void> suspendTag(String tagId, Duration duration);
}
