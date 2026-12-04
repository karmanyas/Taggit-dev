import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:taggit/core/di/core_providers.dart';
import 'package:taggit/core/storage/storage_keys.dart';

/// The RSSI this phone measured for each TAGGIT at exactly 1 m (tag id ->
/// dBm), from *Calibrate distance*. Kept on this phone only: it describes
/// this phone's antenna as much as the tag.
class DistanceCalibrationController extends Notifier<Map<String, double>> {
  @override
  Map<String, double> build() {
    final raw = ref
        .watch(keyValueStoreProvider)
        .getString(PrefKeys.distanceCalibrations);
    if (raw == null) return const {};
    try {
      return {
        for (final MapEntry(:key, :value)
            in (jsonDecode(raw) as Map<String, Object?>).entries)
          if (value is num) key: value.toDouble(),
      };
    } on Object {
      return const {};
    }
  }

  Future<void> save(String tagId, double rssiAt1m) =>
      _write({...state, tagId: rssiAt1m});

  Future<void> reset(String tagId) => _write({...state}..remove(tagId));

  Future<void> _write(Map<String, double> next) async {
    state = next;
    await ref
        .read(keyValueStoreProvider)
        .setString(PrefKeys.distanceCalibrations, jsonEncode(next));
  }
}

final distanceCalibrationProvider =
    NotifierProvider<DistanceCalibrationController, Map<String, double>>(
      DistanceCalibrationController.new,
    );
