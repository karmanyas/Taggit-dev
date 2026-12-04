import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:taggit/app/router/app_routes.dart';
import 'package:taggit/core/extensions/context_extensions.dart';
import 'package:taggit/core/theme/app_tokens.dart';
import 'package:taggit/core/widgets/async_value_view.dart';
import 'package:taggit/core/widgets/primary_button.dart';
import 'package:taggit/core/widgets/tag_glyphs.dart';
import 'package:taggit/core/widgets/taggit_logo.dart';
import 'package:taggit/features/devices/presentation/controllers/devices_controller.dart';
import 'package:taggit/features/devices/presentation/controllers/proximity_controller.dart';
import 'package:taggit/features/devices/presentation/widgets/ble_status_banner.dart';
import 'package:taggit/features/devices/presentation/widgets/device_card.dart';

/// Home: the user's TAGGITs with live proximity, or the "add your first"
/// empty state.
class MyTaggitsPage extends ConsumerWidget {
  const MyTaggitsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Keeps Bluetooth monitoring running while this screen is alive.
    ref.watch(deviceMonitorProvider);
    final devicesAsync = ref.watch(devicesControllerProvider);
    final devices = devicesAsync.value ?? const [];

    void addTaggit() => context.push(AppRoutes.addTaggit);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: TaggitColors.background,
        body: Column(
          children: [
            _Header(count: devices.length),
            const BleStatusBanner(),
            Expanded(
              child: AsyncValueView(
                value: devicesAsync,
                onRetry: () => ref.invalidate(devicesControllerProvider),
                data: (devices) => devices.isEmpty
                    ? _EmptyState(onAdd: addTaggit)
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.xl,
                          AppSpacing.lg,
                          120,
                        ),
                        itemCount: devices.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.lg),
                        itemBuilder: (_, i) => DeviceCard(device: devices[i]),
                      ),
              ),
            ),
          ],
        ),
        floatingActionButton: devices.isEmpty
            ? null
            : AccentButton(
                key: const Key('home.addFab'),
                label: context.l10n.addTaggit,
                elevated: true,
                onPressed: addTaggit,
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: TaggitColors.surface,
        border: Border(bottom: BorderSide(color: TaggitColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.lg + 2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const TaggitLogo(
                    height: 28,
                    crossAxisAlignment: CrossAxisAlignment.start,
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('home.account'),
                    tooltip: l10n.settingsTitle,
                    icon: const Icon(
                      Icons.account_circle_outlined,
                      color: TaggitColors.textSecondary,
                      size: 28,
                    ),
                    onPressed: () => context.push(AppRoutes.settings),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                l10n.myTaggits,
                style: const TextStyle(
                  fontSize: 31,
                  fontWeight: FontWeight.w800,
                  color: TaggitColors.ink,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                count == 0
                    ? l10n.myTaggitsEmptySubtitle
                    : l10n.myTaggitsCount(count),
                style: const TextStyle(
                  fontSize: 15.5,
                  color: TaggitColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const TagTile(size: 88),
            const SizedBox(height: AppSpacing.xl + 4),
            Text(
              l10n.addFirstTaggitTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: TaggitColors.ink,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(
                l10n.addFirstTaggitBody,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16.5,
                  height: 1.45,
                  color: TaggitColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl + 4),
            AccentButton(
              key: const Key('home.addFirst'),
              label: l10n.addTaggit,
              onPressed: onAdd,
            ),
          ],
        ),
      ),
    );
  }
}
