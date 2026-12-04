// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'taggit_device.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$TaggitDevice {

/// Canonical hardware address from the QR code, e.g. `DC:0D:30:32:71:50`.
 String get id;/// User-given name ("Laptop bag").
 String get name; DateTime get addedAt;/// Last time the phone heard this tag over Bluetooth.
 DateTime? get lastSeenAt;/// Where the phone was at [lastSeenAt].
 GeoPoint? get lastLocation;
/// Create a copy of TaggitDevice
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$TaggitDeviceCopyWith<TaggitDevice> get copyWith => _$TaggitDeviceCopyWithImpl<TaggitDevice>(this as TaggitDevice, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as TaggitDevice;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is TaggitDevice&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.addedAt, _this.addedAt) || other.addedAt == _this.addedAt)&&(identical(other.lastSeenAt, _this.lastSeenAt) || other.lastSeenAt == _this.lastSeenAt)&&(identical(other.lastLocation, _this.lastLocation) || other.lastLocation == _this.lastLocation));
}


@override
int get hashCode {
  final _this = this as TaggitDevice;
  return Object.hash(runtimeType,_this.id,_this.name,_this.addedAt,_this.lastSeenAt,_this.lastLocation);
}

@override
String toString() {
  final _this = this as TaggitDevice;
  return 'TaggitDevice(id: ${_this.id}, name: ${_this.name}, addedAt: ${_this.addedAt}, lastSeenAt: ${_this.lastSeenAt}, lastLocation: ${_this.lastLocation})';
}


}

/// @nodoc
abstract mixin class $TaggitDeviceCopyWith<$Res>  {
  factory $TaggitDeviceCopyWith(TaggitDevice value, $Res Function(TaggitDevice) _then) = _$TaggitDeviceCopyWithImpl;
@useResult
$Res call({
 String id, String name, DateTime addedAt, DateTime? lastSeenAt, GeoPoint? lastLocation
});




}
/// @nodoc
class _$TaggitDeviceCopyWithImpl<$Res>
    implements $TaggitDeviceCopyWith<$Res> {
  _$TaggitDeviceCopyWithImpl(this._self, this._then);

  final TaggitDevice _self;
  final $Res Function(TaggitDevice) _then;

/// Create a copy of TaggitDevice
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? addedAt = null,Object? lastSeenAt = freezed,Object? lastLocation = freezed,}) {
  return _then(TaggitDevice(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,addedAt: null == addedAt ? _self.addedAt : addedAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastSeenAt: freezed == lastSeenAt ? _self.lastSeenAt : lastSeenAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastLocation: freezed == lastLocation ? _self.lastLocation : lastLocation // ignore: cast_nullable_to_non_nullable
as GeoPoint?,
  ));
}

}


/// Adds pattern-matching-related methods to [TaggitDevice].
extension TaggitDevicePatterns on TaggitDevice {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _TaggitDevice value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _TaggitDevice() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _TaggitDevice value)  $default,){
final _that = this;
switch (_that) {
case _TaggitDevice():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _TaggitDevice value)?  $default,){
final _that = this;
switch (_that) {
case _TaggitDevice() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  DateTime addedAt,  DateTime? lastSeenAt,  GeoPoint? lastLocation)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _TaggitDevice() when $default != null:
return $default(_that.id,_that.name,_that.addedAt,_that.lastSeenAt,_that.lastLocation);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  DateTime addedAt,  DateTime? lastSeenAt,  GeoPoint? lastLocation)  $default,) {final _that = this;
switch (_that) {
case _TaggitDevice():
return $default(_that.id,_that.name,_that.addedAt,_that.lastSeenAt,_that.lastLocation);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  DateTime addedAt,  DateTime? lastSeenAt,  GeoPoint? lastLocation)?  $default,) {final _that = this;
switch (_that) {
case _TaggitDevice() when $default != null:
return $default(_that.id,_that.name,_that.addedAt,_that.lastSeenAt,_that.lastLocation);case _:
  return null;

}
}

}

/// @nodoc


class _TaggitDevice implements TaggitDevice {
  const _TaggitDevice({required this.id, required this.name, required this.addedAt, this.lastSeenAt, this.lastLocation});
  

/// Canonical hardware address from the QR code, e.g. `DC:0D:30:32:71:50`.
@override final  String id;
/// User-given name ("Laptop bag").
@override final  String name;
@override final  DateTime addedAt;
/// Last time the phone heard this tag over Bluetooth.
@override final  DateTime? lastSeenAt;
/// Where the phone was at [lastSeenAt].
@override final  GeoPoint? lastLocation;

/// Create a copy of TaggitDevice
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$TaggitDeviceCopyWith<_TaggitDevice> get copyWith => __$TaggitDeviceCopyWithImpl<_TaggitDevice>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _TaggitDevice&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.addedAt, addedAt) || other.addedAt == addedAt)&&(identical(other.lastSeenAt, lastSeenAt) || other.lastSeenAt == lastSeenAt)&&(identical(other.lastLocation, lastLocation) || other.lastLocation == lastLocation));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,name,addedAt,lastSeenAt,lastLocation);
}

@override
String toString() {
    return 'TaggitDevice(id: $id, name: $name, addedAt: $addedAt, lastSeenAt: $lastSeenAt, lastLocation: $lastLocation)';
}


}

/// @nodoc
abstract mixin class _$TaggitDeviceCopyWith<$Res> implements $TaggitDeviceCopyWith<$Res> {
  factory _$TaggitDeviceCopyWith(_TaggitDevice value, $Res Function(_TaggitDevice) _then) = __$TaggitDeviceCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, DateTime addedAt, DateTime? lastSeenAt, GeoPoint? lastLocation
});




}
/// @nodoc
class __$TaggitDeviceCopyWithImpl<$Res>
    implements _$TaggitDeviceCopyWith<$Res> {
  __$TaggitDeviceCopyWithImpl(this._self, this._then);

  final _TaggitDevice _self;
  final $Res Function(_TaggitDevice) _then;

/// Create a copy of TaggitDevice
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? addedAt = null,Object? lastSeenAt = freezed,Object? lastLocation = freezed,}) {
  return _then(_TaggitDevice(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,addedAt: null == addedAt ? _self.addedAt : addedAt // ignore: cast_nullable_to_non_nullable
as DateTime,lastSeenAt: freezed == lastSeenAt ? _self.lastSeenAt : lastSeenAt // ignore: cast_nullable_to_non_nullable
as DateTime?,lastLocation: freezed == lastLocation ? _self.lastLocation : lastLocation // ignore: cast_nullable_to_non_nullable
as GeoPoint?,
  ));
}


}

// dart format on
