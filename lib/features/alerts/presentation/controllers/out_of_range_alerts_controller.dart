import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/alerts/alerts_providers.dart';
import 'package:taggit/features/alerts/domain/background_monitor.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';
import 'package:taggit/l10n/gen/app_localizations.dart';

enum OutOfRangeAlertsStatus {
  /// This platform can't monitor in the background (yet).
  unsupported,

  /// Switched off by the user.
  off,

  /// Switched on, but a permission the monitor needs isn't granted.
  needsPermission,

  /// Switched on and allowed: watching whenever the user has TAGGITs.
  on,
}

/// Keeps the platform's background monitor in step with the app: watching the
/// signed-in user's TAGGITs while alerts are on and permitted, stopped
/// otherwise. Whenever the app comes back to the foreground it also moves the
/// sightings the monitor made in the background into the TAGGIT list, which
/// sends them on to the API.
///
/// The app root keeps this alive, so it runs whichever screen is showing.
class OutOfRangeAlertsController extends Notifier<OutOfRangeAlertsStatus> {
  /// Silence before a TAGGIT that was heard counts as out of range. Shorter
  /// alerts sooner, but also for a tag only briefly unheard (deep in a bag,
  /// behind a wall). Alarm timing can add up to about a minute on top.
  static const alertAfter = Duration(minutes: 1);

  /// Background scanning needs Bluetooth and (precise) location; alerts need
  /// notifications.
  static const requiredPermissions = [
    AppPermission.bluetooth,
    AppPermission.location,
    AppPermission.notifications,
  ];

  Future<void> _queue = Future.value();

  /// The setup the monitor was last started with, as JSON; null if stopped.
  String? _started;

  /// Null until known: the monitor may still be running from before a restart.
  bool? _running;

  bool _takeSightings = true;

  BackgroundMonitor get _monitor => ref.read(backgroundMonitorProvider);

  @override
  OutOfRangeAlertsStatus build() {
    if (!ref.watch(backgroundMonitorProvider).isSupported) {
      return OutOfRangeAlertsStatus.unsupported;
    }
    ref
      ..listen(authControllerProvider, (_, _) => unawaited(sync()))
      // Only what the monitor watches: every sighting also changes the list.
      ..listen(
        devicesControllerProvider.select((devices) => _watched(devices.value)),
        (_, _) => unawaited(sync()),
      );
    final lifecycle = AppLifecycleListener(onResume: onAppResumed);
    ref.onDispose(lifecycle.dispose);
    unawaited(sync());
    return _enabled ? OutOfRangeAlertsStatus.on : OutOfRangeAlertsStatus.off;
  }

  bool get _enabled =>
      ref.read(keyValueStoreProvider).getBool(PrefKeys.outOfRangeAlerts) ??
      true;

  /// Permissions may have changed in system settings meanwhile, and starting
  /// from the foreground is what gives the monitor its location access.
  void onAppResumed() {
    _takeSightings = true;
    _started = null;
    unawaited(sync());
  }

  /// The switch in Settings. Turning it on asks for any missing permission.
  Future<void> setEnabled({required bool enabled}) async {
    if (state == OutOfRangeAlertsStatus.unsupported) return;
    await ref
        .read(keyValueStoreProvider)
        .setBool(PrefKeys.outOfRangeAlerts, enabled);
    if (enabled) {
      final permissions = ref.read(permissionServiceProvider);
      for (final permission in requiredPermissions) {
        if (!await permissions.isGranted(permission)) {
          await permissions.request(permission);
        }
      }
    }
    if (!ref.mounted) return;
    state = enabled ? OutOfRangeAlertsStatus.on : OutOfRangeAlertsStatus.off;
    await sync();
  }

  /// Brings the monitor in line with the current state, one call at a time.
  Future<void> sync() => _queue = _queue.then((_) => _applySafely());

  Future<void> _applySafely() async {
    try {
      await _apply();
    } on Object catch (e, st) {
      AppLogger.error(
        'Background monitor sync failed',
        tag: 'alerts',
        error: e,
        stackTrace: st,
      );
    }
  }

  Future<void> _apply() async {
    if (!ref.mounted) return;
    // Still restoring the session: don't stop a monitor that is about to be
    // needed again (stopping also drops its sightings).
    if (!ref.read(authControllerProvider).hasValue) return;
    final enabledStatus = _enabled
        ? OutOfRangeAlertsStatus.on
        : OutOfRangeAlertsStatus.off;
    if (ref.read(currentUserProvider) == null) return _stop(enabledStatus);

    final devices = ref.read(devicesControllerProvider).value;
    if (devices == null) return; // loading; the listener calls again
    if (_takeSightings) {
      _takeSightings = false;
      await _bringInSightings(devices);
      if (!ref.mounted) return;
    }
    if (!_enabled) return _stop(OutOfRangeAlertsStatus.off, devices);
    if (!await _permitted()) {
      if (!ref.mounted) return;
      return _stop(OutOfRangeAlertsStatus.needsPermission, devices);
    }
    if (!ref.mounted) return;
    if (devices.isEmpty) return _stop(OutOfRangeAlertsStatus.on, devices);

    _set(OutOfRangeAlertsStatus.on);
    final setup = _setupFor(devices);
    final key = jsonEncode(setup.toJson());
    if (key == _started) return;
    try {
      await _monitor.start(setup);
      _started = key;
      _running = true;
    } on BackgroundMonitorException catch (e) {
      AppLogger.warning('Background monitor not started: $e', tag: 'alerts');
      if (e.error == BackgroundMonitorError.missingPermission) {
        _set(OutOfRangeAlertsStatus.needsPermission);
      }
    }
  }

  Future<void> _stop(
    OutOfRangeAlertsStatus status, [
    List<TaggitDevice>? devices,
  ]) async {
    _set(status);
    _started = null;
    if (_running == false) return;
    // Stopping forgets sightings not yet taken: keep them while signed in.
    if (devices != null) await _bringInSightings(devices);
    await _monitor.stop();
    _running = false;
  }

  Future<bool> _permitted() async {
    final permissions = ref.read(permissionServiceProvider);
    for (final permission in requiredPermissions) {
      if (!await permissions.isGranted(permission)) return false;
    }
    return true;
  }

  Future<void> _bringInSightings(List<TaggitDevice> devices) async {
    final List<BackgroundSighting> sightings;
    try {
      sightings = await _monitor.takeSightings();
    } on Object catch (e) {
      AppLogger.warning(
        'Background sightings unavailable',
        tag: 'alerts',
        error: e,
      );
      return;
    }
    final known = {for (final d in devices) d.id};
    for (final sighting in sightings) {
      if (!ref.mounted) return;
      if (!known.contains(sighting.id)) continue;
      await ref
          .read(devicesControllerProvider.notifier)
          .recordSighting(
            sighting.id,
            seenAt: sighting.seenAt,
            location: sighting.location,
          );
    }
  }

  MonitorSetup _setupFor(List<TaggitDevice> devices) {
    final l10n = _localizations();
    return MonitorSetup(
      tags: [
        for (final d in devices)
          WatchedTag(
            id: d.id,
            name: d.name,
            alertTitle: l10n.outOfRangeAlertTitle(d.name),
          ),
      ],
      alertAfter: alertAfter,
      simulate: ref.read(appConfigProvider).useSimulatedBle,
      text: MonitorText(
        monitorChannel: l10n.monitorChannelName,
        alertsChannel: l10n.outOfRangeAlerts,
        watchingTitle: l10n.monitorNotificationTitle(devices.length),
        watchingBody: l10n.monitorNotificationBody,
        bluetoothOff: l10n.monitorBluetoothOff,
        alertBody: l10n.outOfRangeAlertBody,
        showLocation: l10n.showLastLocation,
        pausedTitle: l10n.monitorPausedTitle,
        pausedBody: l10n.monitorPausedBody,
      ),
    );
  }

  void _set(OutOfRangeAlertsStatus status) {
    if (ref.mounted && state != status) state = status;
  }

  /// The monitor shows text without a widget tree, so it gets the strings for
  /// the phone's language directly.
  static AppLocalizations _localizations() => lookupAppLocalizations(
    basicLocaleListResolution(
      WidgetsBinding.instance.platformDispatcher.locales,
      AppLocalizations.supportedLocales,
    ),
  );

  static String? _watched(List<TaggitDevice>? devices) => devices == null
      ? null
      : [for (final d in devices) '${d.id} ${d.name}'].join('\n');
}

final outOfRangeAlertsProvider =
    NotifierProvider<OutOfRangeAlertsController, OutOfRangeAlertsStatus>(
      OutOfRangeAlertsController.new,
    );
