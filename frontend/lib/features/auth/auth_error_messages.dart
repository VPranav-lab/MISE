import '../../core/api/api_exception.dart';

/// Turns an [ApiException] from the auth API into a message for the user
/// (API doc §7). Messages stay generic where the backend is deliberately
/// vague, so the app never reveals whether an account exists.
String authErrorMessage(ApiException e) {
  switch (e.code) {
    case ApiException.networkError:
      return "Can't reach MISE. Check your connection and try again.";
    case 'INVALID_CREDENTIALS':
      return 'Incorrect username, email or password.';
    case 'USERNAME_ALREADY_EXISTS':
      return 'This username is already taken.';
    case 'EMAIL_ALREADY_EXISTS':
      return 'An account already uses this email.';
    case 'EMAIL_ALREADY_VERIFIED':
      return 'This email is already verified. You can log in.';
    case 'INVALID_OTP':
      return 'This code is not correct.';
    case 'OTP_EXPIRED':
      return 'This code has expired. Request a new one.';
    case 'OTP_ATTEMPTS_EXCEEDED':
      return 'Too many wrong codes. Request a new one.';
    case 'OTP_COOLDOWN':
    case 'OTP_REQUEST_LIMIT':
    case 'RATE_LIMIT_EXCEEDED':
      final seconds = e.detail('retryAfterSeconds');
      return seconds is int
          ? 'Too many attempts. Try again in $seconds seconds.'
          : 'Too many attempts. Please wait a moment and try again.';
    case 'INVALID_RESET_TOKEN':
    case 'RESET_TOKEN_EXPIRED':
      return 'This reset link has expired. Please start again.';
    case 'VALIDATION_ERROR':
      return 'Please check the highlighted fields.';
    case 'EMAIL_DELIVERY_FAILED':
      return "We couldn't send the email right now. Try again later.";
    default:
      return (e.statusCode ?? 0) >= 500
          ? 'MISE is temporarily unavailable. Try again later.'
          : 'Something went wrong. Please try again.';
  }
}
