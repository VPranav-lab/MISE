import 'dart:convert';

/// Client-side checks that mirror the backend rules (API doc §6), so users
/// get immediate feedback. The server stays the authority.
///
/// Each function follows Flutter's FormFieldValidator convention:
/// it returns an error message, or null when the value is valid.
abstract final class AuthValidators {
  static final _username = RegExp(r'^[A-Za-z0-9_]{3,30}$');
  // Pragmatic check: something@something.something, no spaces.
  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _otp = RegExp(r'^\d{6}$');

  static String? name(String? value, {required String label}) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return '$label is required';
    if (v.length > 80) return '$label must be 80 characters or fewer';
    return null;
  }

  static String? username(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Username is required';
    if (!_username.hasMatch(v)) {
      return '3–30 characters: letters, numbers and underscore only';
    }
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    if (v.length > 254 || !_email.hasMatch(v)) {
      return 'Enter a valid email address';
    }
    return null;
  }

  /// Username or email, used by Login.
  static String? identifier(String? value) =>
      (value?.trim() ?? '').isEmpty ? 'Enter your username or email' : null;

  /// Password for a new account or a reset: at least 12 characters and at
  /// most 72 bytes (bcrypt limit). Not trimmed: spaces count.
  static String? newPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.runes.length < 12) return 'Use at least 12 characters';
    if (utf8.encode(v).length > 72) return 'Password is too long';
    return null;
  }

  /// Password typed at login: only required and within the byte limit.
  static String? loginPassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Enter your password';
    if (utf8.encode(v).length > 72) return 'Password is too long';
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if ((value ?? '').isEmpty) return 'Confirm your password';
    if (value != password) return 'Passwords do not match';
    return null;
  }

  static String? otp(String? value) =>
      _otp.hasMatch(value ?? '') ? null : 'Enter the 6-digit code';
}
