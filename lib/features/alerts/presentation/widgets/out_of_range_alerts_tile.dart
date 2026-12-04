import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/features/alerts/presentation/controllers/out_of_range_alerts_controller.dart';

/// The out-of-range alerts switch on the Account screen.
class OutOfRangeAlertsTile extends ConsumerWidget {
  const OutOfRangeAlertsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final status = ref.watch(outOfRangeAlertsProvider);

    return SwitchListTile(
      key: const Key('settings.outOfRangeAlerts'),
      secondary: const Icon(Icons.notifications_active_outlined),
      title: Text(l10n.outOfRangeAlerts),
      subtitle: Text(switch (status) {
        OutOfRangeAlertsStatus.unsupported => l10n.outOfRangeAlertsUnsupported,
        OutOfRangeAlertsStatus.off => l10n.outOfRangeAlertsOff,
        OutOfRangeAlertsStatus.needsPermission =>
          l10n.outOfRangeAlertsNeedsPermission,
        OutOfRangeAlertsStatus.on => l10n.outOfRangeAlertsOn,
      }),
      value:
          status == OutOfRangeAlertsStatus.on ||
          status == OutOfRangeAlertsStatus.needsPermission,
      onChanged: status == OutOfRangeAlertsStatus.unsupported
          ? null
          : (enabled) => ref
                .read(outOfRangeAlertsProvider.notifier)
                .setEnabled(enabled: enabled),
    );
  }
}
