import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/features/alerts/data/platform_background_monitor.dart';
import 'package:taggit/features/alerts/domain/background_monitor.dart';

/// Dependency wiring for out-of-range alerts.

final backgroundMonitorProvider = Provider<BackgroundMonitor>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? const AndroidBackgroundMonitor()
      : const UnsupportedBackgroundMonitor(),
);
