import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/storage/storage_keys.dart';
import 'package:taggit/features/permissions/data/permission_service.dart';

final permissionServiceProvider = Provider<PermissionService>(
  (ref) => const PermissionHandlerService(),
);

/// Whether the user has been through the permissions screen on this install.
/// The router sends signed-in users there until this is true.
class PermissionsOnboarding extends Notifier<bool> {
  @override
  bool build() =>
      ref.watch(keyValueStoreProvider).getBool(PrefKeys.permissionsOnboarded) ??
      false;

  Future<void> complete() async {
    await ref
        .read(keyValueStoreProvider)
        .setBool(PrefKeys.permissionsOnboarded, true);
    state = true;
  }
}

final permissionsOnboardingProvider =
    NotifierProvider<PermissionsOnboarding, bool>(PermissionsOnboarding.new);

/// The user's location access, re-checked whenever the app comes back to the
/// foreground (they may have changed it in system settings).
final locationAccessProvider = FutureProvider<LocationAccess>((ref) {
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(lifecycle.dispose);
  return ref.watch(permissionServiceProvider).locationAccess();
});
