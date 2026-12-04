import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/primary_button.dart';
import 'package:taggit/core/widgets/taggit_logo.dart';
import 'package:taggit/features/permissions/permissions_providers.dart';

/// Explains and requests the runtime permissions after first sign-in.
/// Denials are not blocking: the home screen shows what is missing.
class PermissionsPage extends ConsumerStatefulWidget {
  const PermissionsPage({super.key});

  @override
  ConsumerState<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends ConsumerState<PermissionsPage> {
  bool _busy = false;

  Future<void> _allow() async {
    if (_busy) return;
    setState(() => _busy = true);
    await ref.read(permissionServiceProvider).requestAll();
    // Completing onboarding makes the router move on to My TAGGITs.
    await ref.read(permissionsOnboardingProvider.notifier).complete();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      (Icons.bluetooth, l10n.permBluetoothTitle, l10n.permBluetoothBody),
      (Icons.location_on, l10n.permLocationTitle, l10n.permLocationBody),
      (Icons.photo_camera, l10n.permCameraTitle, l10n.permCameraBody),
      (
        Icons.notifications,
        l10n.permNotificationsTitle,
        l10n.permNotificationsBody,
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F8),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppBreakpoints.contentMaxWidth,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.xxl,
                AppSpacing.xl,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: TaggitLogo(height: 34)),
                  const SizedBox(height: AppSpacing.xxxl - 8),
                  Text(
                    l10n.permissionsTitle,
                    style: const TextStyle(
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      color: TaggitColors.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.permissionsBody,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.4,
                      color: TaggitColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  for (final (icon, title, body) in items) ...[
                    _PermissionCard(icon: icon, title: title, body: body),
                    const SizedBox(height: AppSpacing.sm + 2),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  PrimaryButton(
                    key: const Key('permissions.allow'),
                    label: l10n.allowPermissions,
                    height: 60,
                    radius: 22,
                    isLoading: _busy,
                    onPressed: _allow,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg + 2,
        vertical: AppSpacing.md + 2,
      ),
      decoration: BoxDecoration(
        color: TaggitColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: TaggitColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: TaggitColors.redSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: TaggitColors.red, size: 28),
          ),
          const SizedBox(width: AppSpacing.lg + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: TaggitColors.ink,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    color: TaggitColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
