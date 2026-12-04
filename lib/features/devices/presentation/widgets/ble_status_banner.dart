import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/features/devices/data/ble/ble_scanner.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';

/// Explains why tags can't be detected and offers the fix: Bluetooth off, not
/// permitted or not available, or (Android) location missing or approximate,
/// which makes Android hide Bluetooth tags. Hidden when everything is fine.
class BleStatusBanner extends ConsumerWidget {
  const BleStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final availability = ref.watch(bleAvailabilityProvider).value;
    // iOS finds Bluetooth tags without location; only Android needs it.
    final location = defaultTargetPlatform == TargetPlatform.android
        ? ref.watch(locationAccessProvider).value
        : null;

    Future<void> fixLocation() async {
      final permissions = ref.read(permissionServiceProvider);
      await permissions.request(AppPermission.location);
      // Once refused too often Android shows no dialog: settings is the way.
      if (await permissions.locationAccess() != LocationAccess.precise) {
        await permissions.openSettings();
      }
      if (context.mounted) ref.invalidate(locationAccessProvider);
    }

    final (
      IconData icon,
      String message,
      String? action,
      Future<void> Function()? onAction,
    ) = switch ((availability, location)) {
      (BleAvailability.poweredOff, _) => (
        Icons.bluetooth_disabled,
        l10n.bleOff,
        l10n.turnOn,
        () async {
          if (defaultTargetPlatform == TargetPlatform.android) {
            await ref.read(bleScannerProvider).requestEnable();
          } else {
            await ref.read(permissionServiceProvider).openSettings();
          }
        },
      ),
      (BleAvailability.unauthorized, _) => (
        Icons.bluetooth_disabled,
        l10n.bleUnauthorized,
        l10n.openSettings,
        () async {
          await ref.read(permissionServiceProvider).openSettings();
        },
      ),
      (BleAvailability.unsupported, _) => (
        Icons.bluetooth_disabled,
        l10n.bleUnsupported,
        null,
        null,
      ),
      (_, LocationAccess.none) => (
        Icons.location_off_outlined,
        l10n.locationOffForBle,
        l10n.allow,
        fixLocation,
      ),
      (_, LocationAccess.approximate) => (
        Icons.location_searching,
        l10n.locationApproximateForBle,
        l10n.turnOn,
        fixLocation,
      ),
      _ => (Icons.bluetooth_disabled, '', null, null),
    };

    if (message.isEmpty) return const SizedBox.shrink();

    return Container(
      key: const Key('bleBanner'),
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        0,
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: TaggitColors.redSoft,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Icon(icon, color: TaggitColors.red),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 14.5, color: TaggitColors.ink),
            ),
          ),
          if (action != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(action)),
        ],
      ),
    );
  }
}
