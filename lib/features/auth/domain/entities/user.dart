import 'package:freezed_annotation/freezed_annotation.dart';

part 'user.freezed.dart';

/// The signed-in user, as the rest of the app sees it.
/// Pure domain object: no JSON, no transport concerns.
@freezed
abstract class User with _$User {
  const factory User({
    required String id,
    required String email,
    required String displayName,
    String? avatarUrl,
  }) = _User;
}
