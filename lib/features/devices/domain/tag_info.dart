/// What a TAGGIT reported about itself the last time the phone connected.
final class TagInfo {
  const TagInfo({
    required this.checkedAt,
    this.batteryPercent,
    this.manufacturer,
    this.model,
    this.firmware,
  });

  factory TagInfo.fromJson(Map<String, Object?> json) => TagInfo(
    checkedAt: DateTime.parse(json['checkedAt']! as String),
    batteryPercent: json['batteryPercent'] as int?,
    manufacturer: json['manufacturer'] as String?,
    model: json['model'] as String?,
    firmware: json['firmware'] as String?,
  );

  final DateTime checkedAt;

  /// 0–100, from the standard Bluetooth Battery Service.
  final int? batteryPercent;

  /// From the standard Device Information Service.
  final String? manufacturer;
  final String? model;
  final String? firmware;

  Map<String, Object?> toJson() => {
    'checkedAt': checkedAt.toUtc().toIso8601String(),
    'batteryPercent': ?batteryPercent,
    'manufacturer': ?manufacturer,
    'model': ?model,
    'firmware': ?firmware,
  };

  @override
  bool operator ==(Object other) =>
      other is TagInfo &&
      other.checkedAt == checkedAt &&
      other.batteryPercent == batteryPercent &&
      other.manufacturer == manufacturer &&
      other.model == model &&
      other.firmware == firmware;

  @override
  int get hashCode =>
      Object.hash(checkedAt, batteryPercent, manufacturer, model, firmware);

  @override
  String toString() =>
      'TagInfo(battery: $batteryPercent%, $manufacturer $model, $firmware)';
}
