import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/api/api_exception.dart';
import 'package:mise/core/session/token_storage.dart';

import '../../helpers/fake_backend.dart';

Map<String, dynamic> _session(String access, String refresh) => {
  'session': {'accessToken': access, 'refreshToken': refresh},
};

void main() {
  late InMemoryTokenStorage tokens;
  late FakeBackend backend;
  late ApiClient client;
  late int expiredCalls;

  setUp(() async {
    tokens = InMemoryTokenStorage();
    await tokens.write(const TokenPair(accessToken: 'old', refreshToken: 'r1'));
    backend = FakeBackend((_) => (200, FakeBackend.ok({})));
    expiredCalls = 0;
    client = ApiClient(
      baseUrl: 'http://test',
      tokens: tokens,
      dio: Dio()..httpClientAdapter = backend,
      onSessionExpired: () => expiredCalls++,
    );
  });

  test('returns data and sends the bearer token', () async {
    backend.handler = (_) => (200, FakeBackend.ok({'user': 'alex'}));

    final data = await client.get('/api/auth/me');

    expect(data, {'user': 'alex'});
    expect(backend.requests.single.authorization, 'Bearer old');
  });

  test('public requests are sent without a token', () async {
    await client.post(
      '/api/auth/login',
      body: {'identifier': 'a'},
      auth: false,
    );
    expect(backend.requests.single.authorization, isNull);
  });

  test('turns an error envelope into an ApiException', () async {
    backend.handler = (_) => (
      400,
      FakeBackend.fail(
        'VALIDATION_ERROR',
        details: [
          {'field': 'body.email', 'message': 'Invalid email address'},
        ],
      ),
    );

    await expectLater(
      client.post('/api/auth/register', body: {}, auth: false),
      throwsA(
        isA<ApiException>()
            .having((e) => e.code, 'code', 'VALIDATION_ERROR')
            .having((e) => e.statusCode, 'status', 400)
            .having((e) => e.fieldErrors['email'], 'email error', isNotNull),
      ),
    );
  });

  test('reports a network error when the server cannot be reached', () async {
    backend.offline = true;
    await expectLater(
      client.get('/api/auth/me'),
      throwsA(isA<ApiException>().having((e) => e.isNetworkError, 'net', true)),
    );
    // Being offline must not log the user out.
    expect(await tokens.read(), isNotNull);
    expect(expiredCalls, 0);
  });

  test('rejects a response that is not a MISE envelope', () async {
    backend.handler = (_) => (502, '<html>Bad gateway</html>');
    await expectLater(
      client.get('/api/auth/me'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          ApiException.invalidResponse,
        ),
      ),
    );
  });

  test('refreshes an expired token once and retries the request', () async {
    backend.handler = (req) {
      if (req.path == '/api/auth/refresh') {
        return (200, FakeBackend.ok(_session('new', 'r2')));
      }
      return req.authorization == 'Bearer new'
          ? (200, FakeBackend.ok({'ok': true}))
          : (401, FakeBackend.fail('TOKEN_EXPIRED'));
    };

    final data = await client.get('/api/auth/me');

    expect(data, {'ok': true});
    expect(backend.requests.map((r) => r.path), [
      '/api/auth/me',
      '/api/auth/refresh',
      '/api/auth/me',
    ]);
    // The refresh request sends the stored refresh token, without a bearer.
    expect(backend.requests[1].body, {'refreshToken': 'r1'});
    expect(backend.requests[1].authorization, isNull);
    // Both tokens were replaced together.
    final stored = await tokens.read();
    expect((stored?.accessToken, stored?.refreshToken), ('new', 'r2'));
  });

  test('concurrent expired requests share a single refresh', () async {
    backend.handler = (req) async {
      if (req.path == '/api/auth/refresh') {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        return (200, FakeBackend.ok(_session('new', 'r2')));
      }
      return req.authorization == 'Bearer new'
          ? (200, FakeBackend.ok({'path': req.path}))
          : (401, FakeBackend.fail('TOKEN_EXPIRED'));
    };

    final results = await Future.wait([
      client.get('/api/a'),
      client.get('/api/b'),
      client.get('/api/c'),
    ]);

    expect(results.map((r) => r['path']), ['/api/a', '/api/b', '/api/c']);
    final refreshes = backend.requests.where(
      (r) => r.path == '/api/auth/refresh',
    );
    expect(refreshes, hasLength(1));
  });

  test('retries only once even if the token is still rejected', () async {
    backend.handler = (req) => req.path == '/api/auth/refresh'
        ? (200, FakeBackend.ok(_session('new', 'r2')))
        : (401, FakeBackend.fail('TOKEN_EXPIRED'));

    await expectLater(client.get('/api/auth/me'), throwsA(isA<ApiException>()));
    expect(backend.requests, hasLength(3));
  });

  test('a rejected refresh ends the session', () async {
    backend.handler = (req) => req.path == '/api/auth/refresh'
        ? (401, FakeBackend.fail('INVALID_REFRESH_TOKEN'))
        : (401, FakeBackend.fail('TOKEN_EXPIRED'));

    await expectLater(
      client.get('/api/auth/me'),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'TOKEN_EXPIRED'),
      ),
    );
    expect(await tokens.read(), isNull);
    expect(expiredCalls, 1);
  });

  test('a revoked session clears the tokens', () async {
    backend.handler = (_) => (401, FakeBackend.fail('INVALID_SESSION'));

    await expectLater(client.get('/api/auth/me'), throwsA(isA<ApiException>()));
    expect(await tokens.read(), isNull);
    expect(expiredCalls, 1);
  });

  test('public request errors never touch the session', () async {
    backend.handler = (_) => (401, FakeBackend.fail('INVALID_CREDENTIALS'));

    await expectLater(
      client.post('/api/auth/login', body: {}, auth: false),
      throwsA(isA<ApiException>()),
    );
    expect(await tokens.read(), isNotNull);
    expect(expiredCalls, 0);
  });
}
