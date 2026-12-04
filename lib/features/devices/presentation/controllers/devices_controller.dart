import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/features/auth/presentation/controllers/auth_controller.dart';
import 'package:taggit/features/devices/devices_providers.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/repositories/device_repository.dart';
import 'package:taggit/features/devices/presentation/controllers/proximity_controller.dart';

/// The signed-in user's registered TAGGITs.
///
/// Shows the cached list immediately, then replaces it with the server's.
class DevicesController extends AsyncNotifier<List<TaggitDevice>> {
  @override
  Future<List<TaggitDevice>> build() async {
    final repository = ref.watch(deviceRepositoryProvider);
    final cached = switch (await repository.loadDevices()) {
      Ok(:final value) => value,
      Err(:final failure) => throw failure,
    };
    if (ref.read(currentUserProvider) != null) {
      unawaited(_syncWith(repository));
    }
    return cached;
  }

  DeviceRepository get _repository => ref.read(deviceRepositoryProvider);
  List<TaggitDevice> get _current => state.value ?? const [];

  /// Fetches the server's list. Failures keep the cached list: offline is
  /// normal, and an expired session is handled by the auth layer.
  Future<void> refresh() => _syncWith(_repository);

  Future<void> _syncWith(DeviceRepository repository) async {
    final result = await repository.syncDevices();
    // Signed in as someone else meanwhile: this list is not theirs.
    if (!ref.mounted || !identical(_repository, repository)) return;
    switch (result) {
      case Ok(:final value):
        state = AsyncData(value);
      case Err(:final failure):
        AppLogger.info('Device sync skipped: $failure', tag: 'devices');
    }
  }

  Future<Result<TaggitDevice>> register(TagIdentity tag, String name) async {
    final result = await _repository.register(tag: tag, name: name);
    if (!ref.mounted) return result;
    switch (result) {
      case Ok(:final value):
        state = AsyncData([..._current, value]);
      case Err(:final failure) when failure.code == DeviceErrors.alreadyAdded:
        // Registered from another phone: show it here too.
        unawaited(refresh());
      case Err():
        break;
    }
    return result;
  }

  Future<Result<TaggitDevice>> rename(String id, String name) async {
    final result = await _repository.rename(id: id, name: name);
    if (result case Ok(:final value) when ref.mounted) _replace(value);
    return result;
  }

  Future<Result<void>> remove(String id) async {
    final result = await _repository.remove(id);
    if (ref.mounted && result.isOk) {
      state = AsyncData([
        for (final d in _current)
          if (d.id != id) d,
      ]);
      ref.read(proximityProvider.notifier).forget(id);
    }
    return result;
  }

  Future<void> recordSighting(
    String id, {
    required DateTime seenAt,
    GeoPoint? location,
  }) async {
    final result = await _repository.recordSighting(
      id: id,
      seenAt: seenAt,
      location: location,
    );
    if (result case Ok(:final value) when ref.mounted) _replace(value);
  }

  void _replace(TaggitDevice device) => state = AsyncData([
    for (final d in _current) d.id == device.id ? device : d,
  ]);
}

final devicesControllerProvider =
    AsyncNotifierProvider<DevicesController, List<TaggitDevice>>(
      DevicesController.new,
    );
