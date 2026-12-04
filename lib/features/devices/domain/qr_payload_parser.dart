import 'dart:convert';

import 'package:taggit/features/devices/domain/entities/taggit_device.dart';

/// Turns the text of a scanned QR code / barcode into a [TagIdentity].
///
/// Accepted formats (the device's Bluetooth address is the identity):
/// - `DC:0D:30:32:71:50`, `DC-0D-30-32-71-50`, `DC0D30327150`
/// - `TAGGIT:DC0D30327150`
/// - `MAC:DC:0D:30:32:71:50,NAME:Backpack`: the format printed on TAGGITs.
///   Keys in any case; pairs separated by `,` `;` `|` or new lines;
///   `ID`/`DEVICEID`/`ADDRESS` also accepted for the address.
/// - `{"mac": "DC:0D:30:32:71:50", "name": "Backpack"}` (`id`/`deviceId`/`address` also accepted)
/// - `https://…?mac=DC0D30327150&name=Backpack` (`id` also accepted)
///
/// Returns `null` for anything else.
abstract final class QrPayloadParser {
  static final _separated = RegExp(r'^[0-9A-Fa-f]{2}([:-][0-9A-Fa-f]{2}){5}$');
  static final _plain = RegExp(r'^[0-9A-Fa-f]{12}$');
  static final _prefix = RegExp(r'^taggit[:/]+', caseSensitive: false);
  static const _idKeys = ['mac', 'id', 'deviceId', 'address'];

  /// `KEY:value` or `KEY=value`; the value may itself contain colons (a MAC).
  static final _pair = RegExp(r'^\s*([A-Za-z][A-Za-z_]*)\s*[:=]\s*(.*?)\s*$');
  static final _pairSeparator = RegExp(r'[,;|\n\r]');
  static const _pairKeys = {'mac', 'id', 'deviceid', 'address', 'name'};

  static TagIdentity? parse(String? raw) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;

    if (text.startsWith('{')) return _fromJson(text);

    final uri = Uri.tryParse(text);
    if (uri != null && uri.hasScheme && uri.queryParameters.isNotEmpty) {
      final params = uri.queryParameters;
      final id = normalizeAddress(
        _idKeys.map((k) => params[k]).whereType<String>().firstOrNull,
      );
      if (id != null) {
        return TagIdentity(id: id, suggestedName: _clean(params['name']));
      }
    }

    if (_fromPairs(text) case final tag?) return tag;

    final id = normalizeAddress(text.replaceFirst(_prefix, ''));
    return id == null ? null : TagIdentity(id: id);
  }

  /// `MAC:E1:FB:F8:CA:8F:82,NAME:Taggit Bag`. A part that isn't a known
  /// `KEY:` continues the previous value, so a name may contain commas.
  static TagIdentity? _fromPairs(String text) {
    final fields = <String, String>{};
    String? lastKey;
    for (final part in text.split(_pairSeparator)) {
      final match = _pair.firstMatch(part);
      final key = match?.group(1)!.toLowerCase();
      if (match != null && _pairKeys.contains(key)) {
        fields[key!] = match.group(2)!;
        lastKey = key;
      } else if (lastKey != null && part.trim().isNotEmpty) {
        fields[lastKey] = '${fields[lastKey]},$part';
      }
    }
    final id = normalizeAddress(
      [
        'mac',
        'id',
        'deviceid',
        'address',
      ].map((k) => fields[k]).whereType<String>().firstOrNull,
    );
    return id == null
        ? null
        : TagIdentity(id: id, suggestedName: _clean(fields['name']));
  }

  /// `dc0d30327150` / `DC-0D-…` -> `DC:0D:30:32:71:50`; `null` if not an address.
  static String? normalizeAddress(String? value) {
    final v = value?.trim() ?? '';
    final String hex;
    if (_separated.hasMatch(v)) {
      hex = v.replaceAll(RegExp('[:-]'), '');
    } else if (_plain.hasMatch(v)) {
      hex = v;
    } else {
      return null;
    }
    final upper = hex.toUpperCase();
    return [for (var i = 0; i < 12; i += 2) upper.substring(i, i + 2)]
        .join(':');
  }

  static TagIdentity? _fromJson(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      final id = normalizeAddress(
        _idKeys.map((k) => decoded[k]).whereType<String>().firstOrNull,
      );
      if (id == null) return null;
      final name = decoded['name'];
      return TagIdentity(
        id: id,
        suggestedName: _clean(name is String ? name : null),
      );
    } on FormatException {
      return null;
    }
  }

  static String? _clean(String? s) {
    final t = s?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
