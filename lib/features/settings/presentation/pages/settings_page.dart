import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/utils/external_links.dart';
import 'package:taggit/features/alerts/presentation/widgets/out_of_range_alerts_tile.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';

/// Account screen, reached from the icon on My TAGGITs.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    final config = ref.watch(appConfigProvider);

    return Scaffold(
      backgroundColor: TaggitColors.background,
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        children: [
          if (user != null)
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: TaggitColors.redSoft,
                foregroundColor: TaggitColors.red,
                child: Icon(Icons.person),
              ),
              title: Text(user.email),
              subtitle: Text(l10n.signedIn),
            ),
          const Divider(),
          const OutOfRangeAlertsTile(),
          ListTile(
            leading: const Icon(Icons.tune),
            title: Text(l10n.appPermissions),
            onTap: () => ref.read(permissionServiceProvider).openSettings(),
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.privacyPolicy),
            onTap: () => openExternalLink(context, config.privacyPolicyUrl),
          ),
          if (!config.isProd)
            ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: Text(l10n.environmentLabel(config.environment.name)),
              subtitle: Text(
                [
                  if (config.useMockApi)
                    l10n.mockApiLabel
                  else
                    config.apiBaseUrl,
                  if (config.useSimulatedBle) l10n.simulatedBleLabel,
                ].join(' · '),
              ),
            ),
          const Divider(),
          ListTile(
            key: const Key('settings.signOut'),
            leading: const Icon(Icons.logout, color: TaggitColors.red),
            title: Text(
              l10n.signOut,
              style: const TextStyle(color: TaggitColors.red),
            ),
            onTap: () => ref.read(authControllerProvider.notifier).signOut(),
          ),
        ],
      ),
    );
  }
}
