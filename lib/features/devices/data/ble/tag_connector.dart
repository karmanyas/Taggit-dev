import 'dart:convert';
import 'dart:typed_data';

import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/features/devices/domain/tag_info.dart';
import 'package:universal_ble/universal_ble.dart';

/// Reads what a TAGGIT reports over a short Bluetooth connection.
abstract interface class TagConnector {
  /// Connects to [deviceId] (as heard while scanning), reads the standard
  /// battery and device-information values, and disconnects. Throws on
  /// failure.
  Future<TagInfo> readInfo(String deviceId);
}

/// Real Bluetooth via `universal_ble`. Only standard GATT services are used,
/// so it works with any tag that has them (TAGGIT hardware does):
/// Battery (0x180F) and Device Information (0x180A).
class UniversalBleTagConnector implements TagConnector {
  const UniversalBleTagConnector({
    this.connectTimeout = const Duration(seconds: 15),
    this.readTimeout = const Duration(seconds: 5),
  });

  final Duration connectTimeout;
  final Duration readTimeout;

  static final _battery = BleUuidParser.string('180f');
  static final _batteryLevel = BleUuidParser.string('2a19');
  static final _deviceInfo = BleUuidParser.string('180a');
  static final _manufacturer = BleUuidParser.string('2a29');
  static final _model = BleUuidParser.string('2a24');
  static final _firmware = BleUuidParser.string('2a26');
  static final _software = BleUuidParser.string('2a28');
  static final _access = BleUuidParser.string('1800');
  static final _deviceName = BleUuidParser.string('2a00');

  @override
  Future<TagInfo> readInfo(String deviceId) async {
    await UniversalBle.connect(deviceId, timeout: connectTimeout);
    try {
      final services = await UniversalBle.discoverServices(
        deviceId,
        timeout: connectTimeout,
      );
      bool has(String service, String characteristic) => services.any(
        (s) =>
            s.uuid == service &&
            s.characteristics.any((c) => c.uuid == characteristic),
      );
      Future<Uint8List?> read(String service, String characteristic) async {
        if (!has(service, characteristic)) return null;
        try {
          return await UniversalBle.read(
            deviceId,
            service,
            characteristic,
            timeout: readTimeout,
          );
        } on Object catch (e) {
          AppLogger.warning(
            'Reading $characteristic failed',
            tag: 'ble',
            error: e,
          );
          return null;
        }
      }

      Future<String?> text(String service, String characteristic) async {
        final bytes = await read(service, characteristic);
        if (bytes == null) return null;
        final value = utf8
            .decode(bytes, allowMalformed: true)
            .replaceAll('\u0000', '')
            .trim();
        return value.isEmpty ? null : value;
      }

      final battery = await read(_battery, _batteryLevel);
      // "BeaconX Pro (M1-PNDA)": the product name is the device name (not
      // visible on iOS) or, on TAGGIT hardware, the software revision.
      final product =
          await text(_access, _deviceName) ??
          await text(_deviceInfo, _software);
      final modelNumber = await text(_deviceInfo, _model);
      return TagInfo(
        checkedAt: DateTime.now(),
        batteryPercent: battery == null || battery.isEmpty
            ? null
            : battery.first.clamp(0, 100),
        manufacturer: await text(_deviceInfo, _manufacturer),
        model: product != null && modelNumber != null && product != modelNumber
            ? '$product ($modelNumber)'
            : product ?? modelNumber,
        firmware: await text(_deviceInfo, _firmware),
      );
    } finally {
      // A beacon stops advertising while connected: let go straight away.
      await UniversalBle.disconnect(deviceId).catchError((Object e) {
        AppLogger.warning('Disconnect failed', tag: 'ble', error: e);
      });
    }
  }
}

/// For emulators and demos (`USE_SIMULATED_BLE=true`): answers like a
/// TAGGIT (MOKO BeaconX Pro) after a short delay.
class SimulatedTagConnector implements TagConnector {
  const SimulatedTagConnector({this.delay = const Duration(seconds: 1)});

  final Duration delay;

  @override
  Future<TagInfo> readInfo(String deviceId) async {
    await Future<void>.delayed(delay);
    return TagInfo(
      checkedAt: DateTime.now(),
      batteryPercent: 72,
      manufacturer: 'MOKO TECHNOLOGY LTD.',
      model: 'BeaconX Pro (M1-PNDA)',
      firmware: 'BXP-D-M1_V1.1.0',
    );
  }
}
