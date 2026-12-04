import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

enum LogLevel { debug, info, warning, error }

/// Single logging entry point for the app.
///
/// Debug/info logs are dropped in release builds. Errors are always forwarded
/// to [errorReporter], which is the hook for Crashlytics / Sentry once a
/// crash-reporting vendor is chosen.
abstract final class AppLogger {
  /// Plug a crash reporter in here during bootstrap.
  static void Function(Object error, StackTrace? stackTrace, String? reason)?
  errorReporter;

  static void debug(String message, {String tag = 'app'}) =>
      _log(LogLevel.debug, message, tag: tag);

  static void info(String message, {String tag = 'app'}) =>
      _log(LogLevel.info, message, tag: tag);

  static void warning(String message, {String tag = 'app', Object? error}) =>
      _log(LogLevel.warning, message, tag: tag, error: error);

  static void error(
    String message, {
    String tag = 'app',
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      LogLevel.error,
      message,
      tag: tag,
      error: error,
      stackTrace: stackTrace,
    );
    if (error != null) errorReporter?.call(error, stackTrace, message);
  }

  static void _log(
    LogLevel level,
    String message, {
    required String tag,
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (kReleaseMode && level.index < LogLevel.warning.index) return;
    developer.log(
      message,
      name: 'taggit.$tag',
      level: switch (level) {
        LogLevel.debug => 500,
        LogLevel.info => 800,
        LogLevel.warning => 900,
        LogLevel.error => 1000,
      },
      error: error,
      stackTrace: stackTrace,
    );
  }
}
