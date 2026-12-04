import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps the screen on while a screen needs live Bluetooth readings (distance
/// calibration): Android pauses the app's Bluetooth scan when the screen
/// turns off. Handled by MainActivity; a no-op off Android.
abstract final class ScreenAwake {
  static const _channel = MethodChannel('com.taggit.taggit/screen');

  static Future<void> keepOn({required bool on}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('keepOn', on);
    } on MissingPluginException {
      // Tests and other hosts.
    }
  }
}
