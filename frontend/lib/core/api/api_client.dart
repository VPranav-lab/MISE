import 'package:dio/dio.dart';

import '../session/token_storage.dart';
import 'api_exception.dart';

/// Single HTTP client shared by every feature (Frontend A and B).
///
/// * Unwraps the MISE envelope and returns `data`, or throws [ApiException].
/// * Adds `Authorization: Bearer <accessToken>` to protected requests.
/// * When the access token has expired (`TOKEN_EXPIRED`), refreshes the
///   session once and retries the request once. Concurrent requests share
///   the same refresh, because the backend rotates the refresh token and
///   a second refresh with the old token would fail (API doc §8.3).
/// * When the session is invalid, clears the tokens and calls
///   [onSessionExpired] so the app can return to the login screen.
class ApiClient {
  ApiClient({
    required String baseUrl,
    // Callers still write `tokens:`; the field itself stays private.
    required this._tokens,
    Dio? dio,
    this.onSessionExpired,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 20),
             ),
           ) {
    _dio.options
      ..baseUrl = baseUrl
      ..contentType = Headers.jsonContentType
      ..responseType = ResponseType.json
      // Every status is handled by _unwrap, so Dio must not throw on 4xx/5xx.
      ..validateStatus = (_) => true;
  }

  final Dio _dio;
  final TokenStorage _tokens;

  /// Called after the stored session was found invalid and cleared.
  void Function()? onSessionExpired;

  /// The refresh in progress, shared by every request that needs it.
  Future<bool>? _refreshInFlight;

  /// Codes meaning the stored session can no longer be used (API doc §7).
  static const _sessionEndedCodes = {
    'INVALID_TOKEN',
    'INVALID_SESSION',
    'UNAUTHORIZED',
    'AUTHENTICATION_REQUIRED',
    'INVALID_AUTHORIZATION_HEADER',
  };

  Future<Map<String, dynamic>> get(String path, {bool auth = true}) =>
      _send('GET', path, auth: auth);

  Future<Map<String, dynamic>> post(
    String path, {
    Object? body,
    bool auth = true,
  }) => _send('POST', path, body: body, auth: auth);

  Future<Map<String, dynamic>> patch(
    String path, {
    Object? body,
    bool auth = true,
  }) => _send('PATCH', path, body: body, auth: auth);

  Future<Map<String, dynamic>> delete(String path, {bool auth = true}) =>
      _send('DELETE', path, auth: auth);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Object? body,
    required bool auth,
    bool isRetry = false,
  }) async {
    final headers = <String, String>{};
    if (auth) {
      final tokens = await _tokens.read();
      if (tokens != null) {
        headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }

    try {
      final response = await _dio.request<Object?>(
        path,
        data: body,
        options: Options(method: method, headers: headers),
      );
      return _unwrap(response);
    } on DioException catch (e) {
      // The server answered, but not with JSON (e.g. an HTML proxy error).
      if (e.response != null || e.error is FormatException) {
        throw ApiException(
          code: ApiException.invalidResponse,
          message: 'Unexpected response from the server',
          statusCode: e.response?.statusCode,
        );
      }
      // No HTTP response at all: offline, timeout, wrong address...
      throw ApiException(
        code: ApiException.networkError,
        message: e.message ?? 'Could not reach the server',
      );
    } on ApiException catch (e) {
      if (!auth) rethrow;

      if (e.code == 'TOKEN_EXPIRED' && !isRetry) {
        final refreshed = await _refreshSession();
        if (refreshed) {
          return _send(method, path, body: body, auth: auth, isRetry: true);
        }
      } else if (_sessionEndedCodes.contains(e.code)) {
        await _endSession();
      }
      rethrow;
    }
  }

  Map<String, dynamic> _unwrap(Response<Object?> response) {
    final json = response.data;
    if (json is! Map<String, dynamic>) {
      throw ApiException(
        code: ApiException.invalidResponse,
        message: 'Unexpected response from the server',
        statusCode: response.statusCode,
      );
    }

    final status = response.statusCode ?? 0;
    if (json['success'] == true && status < 400) {
      final data = json['data'];
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    }

    final error = json['error'];
    final errorMap = error is Map<String, dynamic> ? error : null;
    throw ApiException(
      code: errorMap?['code'] as String? ?? 'HTTP_$status',
      message: json['message'] as String? ?? 'Request failed',
      statusCode: status,
      details: errorMap?['details'],
    );
  }

  /// Starts a refresh, or joins the one already running.
  Future<bool> _refreshSession() {
    return _refreshInFlight ??= _doRefresh().whenComplete(
      () => _refreshInFlight = null,
    );
  }

  Future<bool> _doRefresh() async {
    final tokens = await _tokens.read();
    if (tokens == null) {
      await _endSession();
      return false;
    }
    try {
      final data = await _send(
        'POST',
        '/api/auth/refresh',
        body: {'refreshToken': tokens.refreshToken},
        auth: false,
      );
      await saveSessionTokens(data);
      return true;
    } on ApiException catch (e) {
      // Offline: keep the session, the user is not logged out by a bad network.
      if (e.isNetworkError) rethrow;
      await _endSession();
      return false;
    }
  }

  /// Saves the tokens of an authenticated response (login, verify-email,
  /// refresh): `data.session.accessToken` and `data.session.refreshToken`.
  Future<void> saveSessionTokens(Map<String, dynamic> data) async {
    final session = data['session'] as Map<String, dynamic>;
    await _tokens.write(
      TokenPair(
        accessToken: session['accessToken'] as String,
        refreshToken: session['refreshToken'] as String,
      ),
    );
  }

  Future<void> _endSession() async {
    await _tokens.clear();
    onSessionExpired?.call();
  }
}
