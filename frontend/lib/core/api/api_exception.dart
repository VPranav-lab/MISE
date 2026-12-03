/// Error returned by the MISE backend, or raised when it cannot be reached.
///
/// The backend answers failures with:
///   { "success": false, "message": "...", "error": { "code": "...", "details": ... } }
/// The app must base its logic on [code], never on the English [message]
/// (API doc §2).
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.statusCode,
    this.details,
  });

  /// The device could not reach the server (offline, timeout, wrong URL).
  static const networkError = 'NETWORK_ERROR';

  /// The server answered something that is not a MISE envelope.
  static const invalidResponse = 'INVALID_RESPONSE';

  /// Machine-readable error code, e.g. `INVALID_CREDENTIALS`.
  final String code;
  final String message;

  /// HTTP status, null for network errors.
  final int? statusCode;

  /// Optional extra data: a list of field errors for `VALIDATION_ERROR`,
  /// or an object such as `{ "email": ... }` or `{ "retryAfterSeconds": 30 }`.
  final Object? details;

  bool get isNetworkError => code == networkError;

  /// Field errors of a `VALIDATION_ERROR`, keyed by form field name.
  ///
  /// The backend reports fields as `body.email`; the `body.` prefix is
  /// removed so screens can look up `fieldErrors['email']` directly.
  Map<String, String> get fieldErrors {
    final list = details;
    if (list is! List) return const {};
    final result = <String, String>{};
    for (final item in list) {
      if (item is Map && item['field'] is String && item['message'] is String) {
        final field = (item['field'] as String).replaceFirst('body.', '');
        result.putIfAbsent(field, () => item['message'] as String);
      }
    }
    return result;
  }

  /// A value from an object-shaped [details], e.g. `detail('email')`.
  Object? detail(String key) {
    final map = details;
    return map is Map ? map[key] : null;
  }

  @override
  String toString() => 'ApiException($statusCode $code: $message)';
}
