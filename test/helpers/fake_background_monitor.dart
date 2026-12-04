import 'package:taggit/features/alerts/domain/background_monitor.dart';

/// In-memory stand-in for the platform's background monitor.
class FakeBackgroundMonitor implements BackgroundMonitor {
  FakeBackgroundMonitor({this.isSupported = true});

  @override
  final bool isSupported;

  /// What it is watching with; null while stopped.
  MonitorSetup? running;
  int starts = 0;
  int stops = 0;

  /// Sightings "recorded in the background", handed over by [takeSightings].
  final pending = <BackgroundSighting>[];

  /// Makes the next starts fail.
  BackgroundMonitorError? failWith;

  @override
  Future<void> start(MonitorSetup setup) async {
    if (failWith case final error?) throw BackgroundMonitorException(error);
    starts++;
    running = setup;
  }

  @override
  Future<void> stop() async {
    stops++;
    running = null;
    pending.clear();
  }

  /// Tags suspended, in order, with how long.
  final suspended = <(String, Duration)>[];

  @override
  Future<void> suspendTag(String tagId, Duration duration) async =>
      suspended.add((tagId, duration));

  @override
  Future<List<BackgroundSighting>> takeSightings() async {
    final taken = [...pending];
    pending.clear();
    return taken;
  }
}
