import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_exception.dart';

void main() {
  test('fieldErrors strips the body. prefix and keeps the first message', () {
    const e = ApiException(
      code: 'VALIDATION_ERROR',
      message: 'Request validation failed',
      statusCode: 400,
      details: [
        {'field': 'body.email', 'message': 'Invalid email address'},
        {'field': 'body.email', 'message': 'Second message ignored'},
        {'field': 'body.password', 'message': 'Too short'},
      ],
    );
    expect(e.fieldErrors, {
      'email': 'Invalid email address',
      'password': 'Too short',
    });
  });

  test('fieldErrors is empty when details is not a list', () {
    const e = ApiException(
      code: 'EMAIL_NOT_VERIFIED',
      message: 'Email not verified',
      details: {'email': 'alex@example.com'},
    );
    expect(e.fieldErrors, isEmpty);
    expect(e.detail('email'), 'alex@example.com');
  });

  test('isNetworkError', () {
    const e = ApiException(code: ApiException.networkError, message: 'Offline');
    expect(e.isNetworkError, isTrue);
  });
}
