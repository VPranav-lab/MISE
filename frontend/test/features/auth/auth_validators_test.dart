import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/auth/auth_validators.dart';

void main() {
  test('username: 3–30 letters, digits or underscore', () {
    expect(AuthValidators.username('alex_morgan'), isNull);
    expect(AuthValidators.username('ab'), isNotNull);
    expect(AuthValidators.username('alex morgan'), isNotNull);
    expect(AuthValidators.username('é_accent'), isNotNull);
    expect(AuthValidators.username('a' * 31), isNotNull);
  });

  test('email', () {
    expect(AuthValidators.email(' alex@example.com '), isNull);
    expect(AuthValidators.email('alex@'), isNotNull);
    expect(AuthValidators.email(''), isNotNull);
  });

  test('new password: at least 12 code points, at most 72 bytes', () {
    expect(AuthValidators.newPassword('MisePassword1'), isNull);
    expect(AuthValidators.newPassword('short'), isNotNull);
    // 12 characters but each "é" is 2 bytes: still valid (24 bytes).
    expect(AuthValidators.newPassword('é' * 12), isNull);
    // 40 "é" = 80 bytes: over the limit.
    expect(AuthValidators.newPassword('é' * 40), isNotNull);
  });

  test('confirm password must match exactly, spaces included', () {
    expect(AuthValidators.confirmPassword('abc ', 'abc '), isNull);
    expect(AuthValidators.confirmPassword('abc', 'abc '), isNotNull);
  });

  test('otp: exactly six digits, leading zeros allowed', () {
    expect(AuthValidators.otp('048291'), isNull);
    expect(AuthValidators.otp('48291'), isNotNull);
    expect(AuthValidators.otp('04829a'), isNotNull);
  });

  test('names are required and at most 80 characters', () {
    expect(AuthValidators.name('Alex', label: 'First name'), isNull);
    expect(
      AuthValidators.name('  ', label: 'First name'),
      'First name is required',
    );
    expect(AuthValidators.name('a' * 81, label: 'Last name'), isNotNull);
  });
}
