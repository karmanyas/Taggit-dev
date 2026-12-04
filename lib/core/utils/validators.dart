/// Pure input validators, shared by forms. Return booleans so the caller owns
/// the (localized) error message.
abstract final class Validators {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static bool isEmail(String? value) =>
      value != null && _email.hasMatch(value.trim());

  static bool hasMinLength(String? value, int min) =>
      value != null && value.length >= min;
}
