import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:taggit/features/auth/domain/entities/user.dart';

part 'auth_dtos.freezed.dart';
part 'auth_dtos.g.dart';

/// Wire format of a user (`User` in `docs/api/openapi.yaml`).
@freezed
abstract class UserDto with _$UserDto {
  const factory UserDto({
    required String id,
    required String email,
    String? displayName,
    String? avatarUrl,
  }) = _UserDto;

  factory UserDto.fromJson(Map<String, dynamic> json) =>
      _$UserDtoFromJson(json);
}

/// Response of `POST /auth/otp/verify` (`Session`).
@freezed
abstract class AuthSessionDto with _$AuthSessionDto {
  const factory AuthSessionDto({
    required String accessToken,
    required UserDto user,
    String? refreshToken,
  }) = _AuthSessionDto;

  factory AuthSessionDto.fromJson(Map<String, dynamic> json) =>
      _$AuthSessionDtoFromJson(json);
}

extension UserDtoMapper on UserDto {
  User toDomain() => User(
    id: id,
    email: email,
    displayName: _nameOrFallback(displayName, email),
    avatarUrl: avatarUrl,
  );
}

/// Accounts are created from an email alone, so the name is optional:
/// fall back to the part of the email before `@`.
String _nameOrFallback(String? name, String email) {
  if (name != null && name.trim().isNotEmpty) return name.trim();
  final local = email.split('@').first;
  return local.isEmpty ? email : local[0].toUpperCase() + local.substring(1);
}
