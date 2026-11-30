import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_exception.dart';
import 'package:mise/features/auth/auth_error_messages.dart';

ApiException _e(String code, {int? status, Object? details}) => ApiException(
  code: code,
  message: code,
  statusCode: status,
  details: details,
);

void main() {
  test('known codes get a specific message', () {
    expect(
      authErrorMessage(_e('INVALID_CREDENTIALS')),
      'Incorrect username, email or password.',
    );
    expect(
      authErrorMessage(_e(ApiException.networkError)),
      contains('connection'),
    );
  });

  test('rate limits mention the wait when the server gives it', () {
    expect(
      authErrorMessage(
        _e('RATE_LIMIT_EXCEEDED', details: {'retryAfterSeconds': 30}),
      ),
      'Too many attempts. Try again in 30 seconds.',
    );
  });

  test('unknown server errors stay generic', () {
    expect(
      authErrorMessage(_e('INTERNAL_SERVER_ERROR', status: 500)),
      'MISE is temporarily unavailable. Try again later.',
    );
    expect(
      authErrorMessage(_e('SOMETHING_NEW', status: 400)),
      contains('wrong'),
    );
  });
}
