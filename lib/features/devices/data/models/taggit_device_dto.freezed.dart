// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'taggit_device_dto.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$TaggitDeviceDto {

 String get id; String get name; DateTime get addedAt; DateTime? get lastSeenAt; double? get lastLatitude; double? get lastLongitude;
/// Create a copy of TaggitDeviceDto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TaggitDeviceDtoCopyWith<TaggitDeviceDto> get copyWith => _$TaggitDeviceDtoCopyWithImpl<TaggitDeviceDto>(this as TaggitDeviceDto, _$identity);

  /// Serializes this TaggitDeviceDto to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as TaggitDeviceDto;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TaggitDeviceDto&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.addedAt, _this.addedAt) || other.addedAt == _this.addedAt)&&(identical(other.lastSeenAt, _this.lastSeenAt) || other.lastSeenAt == _this.lastSeenAt)&&(identical(other.lastLatitude, _this.lastLatitude) || other.lastLatitude == _this.lastLatitude)&&(identical(other.lastLongitude, _this.lastLongitude) || other.lastLongitude == _this.lastLongitude));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as TaggitDeviceDto;
  return Object.hash(runtimeType,_this.id,_this.name,_this.addedAt,_this.lastSeenAt,_this.lastLatitude,_this.lastLongitude);
}

@override
String toString() {
  final _this = this as TaggitDeviceDto;
  return 'TaggitDeviceDto(id: ${_this.id}, name: ${_this.name}, addedAt: ${_this.addedAt}, lastSeenAt: ${_this.lastSeenAt}, lastLatitude: ${_this.lastLatitude}, lastLongitude: ${_this.lastLongitude})';
}


}

/// @nodoc
abstract mixin class $TaggitDeviceDtoCopyWith<$Res>  {
  factory $TaggitDeviceDtoCopyWith(TaggitDeviceDto value, $Res Function(TaggitDeviceDto) _then) = _$TaggitDeviceDtoCopyWithImpl;
@useResult
$Res call({
 String id, String name, DateTime addedAt, DateTime? lastSeenAt, double? lastLatitude, double? lastLongitude
});




}
/// @nodoc
class _$TaggitDeviceDtoCopyWithImpl<$Res>
    implements $TaggitDeviceDtoCopyWith<$Res> {
  _$TaggitDeviceDtoCopyWithImpl(this._self, this._then);

  final TaggitDeviceDto _self;
  final $Res Function(TaggitDeviceDto) _then;

/// Create a copy of TaggitDeviceDto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? addedAt = null,Object? lastSeenAt = freezed,Object? lastLatitude = freezed,Object? lastLongitude = freezed,}) {
  return _then(TaggitDeviceDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,addedAt: null == addedAt ? _self.addedAt : addedAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastSeenAt: freezed == lastSeenAt ? _self.lastSeenAt : lastSeenAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastLatitude: freezed == lastLatitude ? _self.lastLatitude : lastLatitude // ignore: cast_nullable_to_non_nullable
as double?,lastLongitude: freezed == lastLongitude ? _self.lastLongitude : lastLongitude // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}

}


/// Adds pattern-matching-related methods to [TaggitDeviceDto].
extension TaggitDeviceDtoPatterns on TaggitDeviceDto {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TaggitDeviceDto value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TaggitDeviceDto() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TaggitDeviceDto value)  $default,){
final _that = this;
switch (_that) {
case _TaggitDeviceDto():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TaggitDeviceDto value)?  $default,){
final _that = this;
switch (_that) {
case _TaggitDeviceDto() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  DateTime addedAt,  DateTime? lastSeenAt,  double? lastLatitude,  double? lastLongitude)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TaggitDeviceDto() when $default != null:
return $default(_that.id,_that.name,_that.addedAt,_that.lastSeenAt,_that.lastLatitude,_that.lastLongitude);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  DateTime addedAt,  DateTime? lastSeenAt,  double? lastLatitude,  double? lastLongitude)  $default,) {final _that = this;
switch (_that) {
case _TaggitDeviceDto():
return $default(_that.id,_that.name,_that.addedAt,_that.lastSeenAt,_that.lastLatitude,_that.lastLongitude);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  DateTime addedAt,  DateTime? lastSeenAt,  double? lastLatitude,  double? lastLongitude)?  $default,) {final _that = this;
switch (_that) {
case _TaggitDeviceDto() when $default != null:
return $default(_that.id,_that.name,_that.addedAt,_that.lastSeenAt,_that.lastLatitude,_that.lastLongitude);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _TaggitDeviceDto implements TaggitDeviceDto {
  const _TaggitDeviceDto({required this.id, required this.name, required this.addedAt, this.lastSeenAt, this.lastLatitude, this.lastLongitude});
  factory _TaggitDeviceDto.fromJson(Map<String, dynamic> json) => _$TaggitDeviceDtoFromJson(json);

@override final  String id;
@override final  String name;
@override final  DateTime addedAt;
@override final  DateTime? lastSeenAt;
@override final  double? lastLatitude;
@override final  double? lastLongitude;

/// Create a copy of TaggitDeviceDto
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TaggitDeviceDtoCopyWith<_TaggitDeviceDto> get copyWith => __$TaggitDeviceDtoCopyWithImpl<_TaggitDeviceDto>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$TaggitDeviceDtoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TaggitDeviceDto&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.addedAt, addedAt) || other.addedAt == addedAt)&&(identical(other.lastSeenAt, lastSeenAt) || other.lastSeenAt == lastSeenAt)&&(identical(other.lastLatitude, lastLatitude) || other.lastLatitude == lastLatitude)&&(identical(other.lastLongitude, lastLongitude) || other.lastLongitude == lastLongitude));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,addedAt,lastSeenAt,lastLatitude,lastLongitude);
}

@override
String toString() {
    return 'TaggitDeviceDto(id: $id, name: $name, addedAt: $addedAt, lastSeenAt: $lastSeenAt, lastLatitude: $lastLatitude, lastLongitude: $lastLongitude)';
}


}

/// @nodoc
abstract mixin class _$TaggitDeviceDtoCopyWith<$Res> implements $TaggitDeviceDtoCopyWith<$Res> {
  factory _$TaggitDeviceDtoCopyWith(_TaggitDeviceDto value, $Res Function(_TaggitDeviceDto) _then) = __$TaggitDeviceDtoCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, DateTime addedAt, DateTime? lastSeenAt, double? lastLatitude, double? lastLongitude
});




}
/// @nodoc
class __$TaggitDeviceDtoCopyWithImpl<$Res>
    implements _$TaggitDeviceDtoCopyWith<$Res> {
  __$TaggitDeviceDtoCopyWithImpl(this._self, this._then);

  final _TaggitDeviceDto _self;
  final $Res Function(_TaggitDeviceDto) _then;

/// Create a copy of TaggitDeviceDto
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? addedAt = null,Object? lastSeenAt = freezed,Object? lastLatitude = freezed,Object? lastLongitude = freezed,}) {
  return _then(_TaggitDeviceDto(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,addedAt: null == addedAt ? _self.addedAt : addedAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastSeenAt: freezed == lastSeenAt ? _self.lastSeenAt : lastSeenAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastLatitude: freezed == lastLatitude ? _self.lastLatitude : lastLatitude // ignore: cast_nullable_to_non_nullable
as double?,lastLongitude: freezed == lastLongitude ? _self.lastLongitude : lastLongitude // ignore: cast_nullable_to_non_nullable
as double?,
  ));
}


}

// dart format on
