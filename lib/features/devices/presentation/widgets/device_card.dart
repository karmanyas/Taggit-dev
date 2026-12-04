import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/utils/external_links.dart';
import 'package:taggit/core/widgets/tag_glyphs.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/devices/presentation/controllers/proximity_controller.dart';
import 'package:taggit/features/devices/presentation/formatting.dart';
import 'package:taggit/features/devices/presentation/widgets/calibrate_distance_sheet.dart';
import 'package:taggit/features/devices/presentation/widgets/name_taggit_sheet.dart';
import 'package:taggit/features/devices/presentation/widgets/tag_link_sheet.dart';

enum _MenuAction { info, calibrate, rename, showOnMap, remove }

/// One TAGGIT in the My TAGGITs list: name, Nearby / Not detected, last
/// seen, hardware address, estimated distance and an actions menu.
class DeviceCard extends ConsumerWidget {
  const DeviceCard({required this.device, super.key});

  final TaggitDevice device;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final proximity = ref.watch(
      proximityProvider.select((all) => all[device.id]),
    );
    final now = ref.watch(nowTickerProvider).value ?? DateTime.now();
    final nearby = proximity?.isNearbyAt(now) ?? false;
    final lastSeen = proximity?.seenAt ?? device.lastSeenAt;
    final statusColor = nearby ? TaggitColors.nearby : TaggitColors.notDetected;
    final location = device.lastLocation;

    return Container(
      key: Key('device.${device.id}'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg + 4,
        AppSpacing.lg + 4,
        AppSpacing.xs,
        AppSpacing.lg + 4,
      ),
      decoration: BoxDecoration(
        color: TaggitColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: TaggitColors.border.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const TagTile(size: 56),
          const SizedBox(width: AppSpacing.lg + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.3,
                    color: TaggitColors.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        nearby ? l10n.statusNearby : l10n.statusNotDetected,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: statusColor,
                        ),
                      ),
                    ),
                    // Distance sits on the status line, as in the design.
                    InkWell(
                      key: Key('device.${device.id}.distance'),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: location == null
                          ? null
                          : () => openExternalLink(
                              context,
                              googleMapsUrl(
                                location.latitude,
                                location.longitude,
                              ),
                            ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xxs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on,
                              color: TaggitColors.blue,
                              size: 26,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              nearby && proximity != null
                                  ? formatDistance(proximity.distanceMeters)
                                  : '–',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: TaggitColors.blue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm + 2),
                Text(
                  l10n.lastSeen(formatLastSeen(l10n, lastSeen, now)),
                  style: const TextStyle(
                    fontSize: 15,
                    color: TaggitColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  device.id,
                  style: const TextStyle(
                    fontSize: 12.5,
                    letterSpacing: 0.6,
                    color: TaggitColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<_MenuAction>(
            key: Key('device.${device.id}.menu'),
            icon: const Icon(
              Icons.more_vert,
              color: TaggitColors.textSecondary,
            ),
            onSelected: (action) => _onAction(context, ref, action),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _MenuAction.info,
                child: Text(l10n.deviceInfo),
              ),
              PopupMenuItem(
                value: _MenuAction.calibrate,
                child: Text(l10n.calibrateDistance),
              ),
              PopupMenuItem(
                value: _MenuAction.rename,
                child: Text(l10n.rename),
              ),
              PopupMenuItem(
                value: _MenuAction.showOnMap,
                enabled: location != null,
                child: Text(l10n.showLastLocation),
              ),
              PopupMenuItem(
                value: _MenuAction.remove,
                child: Text(
                  l10n.remove,
                  style: const TextStyle(color: TaggitColors.red),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    _MenuAction action,
  ) async {
    final l10n = context.l10n;
    final controller = ref.read(devicesControllerProvider.notifier);
    switch (action) {
      case _MenuAction.info:
        await showTagInfoSheet(context, device);
      case _MenuAction.calibrate:
        await showCalibrateDistanceSheet(context, device);
      case _MenuAction.rename:
        final name = await showNameTaggitSheet(
          context,
          title: l10n.renameTaggitTitle,
          initialName: device.name,
        );
        if (name == null || !context.mounted) return;
        final result = await controller.rename(device.id, name);
        if (result case Err(:final failure) when context.mounted) {
          context.showSnackBar(failure.message, isError: true);
        }
      case _MenuAction.showOnMap:
        final location = device.lastLocation;
        if (location != null) {
          await openExternalLink(
            context,
            googleMapsUrl(location.latitude, location.longitude),
          );
        }
      case _MenuAction.remove:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(l10n.removeTaggitTitle),
            content: Text(l10n.removeTaggitBody(device.name)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(
                  foregroundColor: TaggitColors.textSecondary,
                ),
                child: Text(l10n.cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(l10n.remove),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return;
        final result = await controller.remove(device.id);
        if (result case Err(:final failure) when context.mounted) {
          context.showSnackBar(failure.message, isError: true);
        }
    }
  }
}
