import 'dart:async';

import 'package:taggit/core/error/failure.dart';
import 'package:taggit/core/error/result.dart';
import 'package:taggit/core/location/location_service.dart';
import 'package:taggit/core/logging/app_logger.dart';
import 'package:taggit/features/devices/data/datasources/device_data_sources.dart';
import 'package:taggit/features/devices/data/models/taggit_device_dto.dart';
import 'package:taggit/features/devices/domain/entities/taggit_device.dart';
import 'package:taggit/features/devices/domain/repositories/device_repository.dart';

class DeviceRepositoryImpl implements DeviceRepository {
  DeviceRepositoryImpl({required this._local, required this._remote});

  final DeviceLocalDataSource _local;
  final DeviceRemoteDataSource _remote;

  /// Operations that write the cache run one at a time, so a sync that
  /// started before a registration can't overwrite it with an older list.
  Future<void> _queue = Future.value();

  Future<T> _serially<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  @override
  Future<Result<List<TaggitDevice>>> loadDevices() =>
      runGuarded(() async => [for (final d in _local.readAll()) d.toDomain()]);

  @override
  Future<Result<List<TaggitDevice>>> syncDevices() => runGuarded(
    () => _serially(() async {
      final server = await _remote.fetchAll();
      final cached = {for (final d in _local.readAll()) d.id: d};
      final merged = [
        for (final d in server) _withNewerSighting(d, cached[d.id]),
      ]..sort((a, b) => a.addedAt.compareTo(b.addedAt));
      await _local.writeAll(merged);
      return [for (final d in merged) d.toDomain()];
    }),
  );

  @override
  Future<Result<TaggitDevice>> register({
    required TagIdentity tag,
    required String name,
  }) => runGuarded(
    () => _serially(() async {
      final existing = _local.readAll();
      if (existing.any((d) => d.id == tag.id)) {
        throw const ValidationFailure(
          message: 'This TAGGIT is already in your list.',
          code: DeviceErrors.alreadyAdded,
        );
      }
      final created = await _remote.register(id: tag.id, name: name.trim());
      await _local.writeAll([...existing, created]);
      return created.toDomain();
    }),
  );

  @override
  Future<Result<TaggitDevice>> rename({
    required String id,
    required String name,
  }) => runGuarded(
    () => _serially(() async {
      final trimmed = name.trim();
      await _remote.rename(id: id, name: trimmed);
      return _update(id, (d) => d.copyWith(name: trimmed));
    }),
  );

  @override
  Future<Result<void>> remove(String id) => runGuarded(
    () => _serially(() async {
      await _remote.remove(id);
      await _local.writeAll([
        for (final d in _local.readAll())
          if (d.id != id) d,
      ]);
    }),
  );

  @override
  Future<Result<TaggitDevice>> recordSighting({
    required String id,
    required DateTime seenAt,
    GeoPoint? location,
  }) => runGuarded(() async {
    var newer = false;
    final updated = await _serially(
      () => _update(id, (d) {
        // Background sightings arrive late: never go back in time.
        if (d.lastSeenAt case final last? when !seenAt.isAfter(last)) return d;
        newer = true;
        return d.copyWith(
          lastSeenAt: seenAt,
          lastLatitude: location?.latitude ?? d.lastLatitude,
          lastLongitude: location?.longitude ?? d.lastLongitude,
        );
      }),
    );
    if (newer) unawaited(_reportLastSeen(id, seenAt, location));
    return updated;
  });

  /// Best effort: the next sighting retries, so failures are only logged.
  Future<void> _reportLastSeen(
    String id,
    DateTime seenAt,
    GeoPoint? location,
  ) async {
    try {
      await _remote.reportLastSeen(id: id, seenAt: seenAt, location: location);
    } on Object catch (e) {
      AppLogger.warning('Last-seen report failed', tag: 'devices', error: e);
    }
  }

  Future<TaggitDevice> _update(
    String id,
    TaggitDeviceDto Function(TaggitDeviceDto) change,
  ) async {
    final all = _local.readAll();
    final index = all.indexWhere((d) => d.id == id);
    if (index < 0) {
      throw ValidationFailure(message: 'Unknown TAGGIT $id.');
    }
    all[index] = change(all[index]);
    await _local.writeAll(all);
    return all[index].toDomain();
  }

  /// The server's record, with this phone's last sighting if that is newer.
  static TaggitDeviceDto _withNewerSighting(
    TaggitDeviceDto server,
    TaggitDeviceDto? cached,
  ) {
    final cachedSeen = cached?.lastSeenAt;
    final serverSeen = server.lastSeenAt;
    if (cached == null || cachedSeen == null) return server;
    if (serverSeen != null && !cachedSeen.isAfter(serverSeen)) return server;
    return server.copyWith(
      lastSeenAt: cachedSeen,
      lastLatitude: cached.lastLatitude,
      lastLongitude: cached.lastLongitude,
    );
  }
}
