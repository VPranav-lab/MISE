import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/api/api_exception.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/features/auth/data/auth_repository.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';

void main() {
  late InMemoryTokenStorage tokens;
  late FakeBackend backend;
  late AuthRepository repo;

  setUp(() {
    tokens = InMemoryTokenStorage();
    backend = FakeBackend((_) => (200, FakeBackend.ok({})));
    final api = ApiClient(
      baseUrl: 'http://test',
      tokens: tokens,
      dio: Dio()..httpClientAdapter = backend,
    );
    repo = AuthRepository(api: api, tokens: tokens);
  });

  test('register normalises the email and keeps passwords untouched', () async {
    backend.handler = (_) => (
      201,
      FakeBackend.ok({'expiresInSeconds': 600, 'resendAfterSeconds': 60}),
    );

    final timing = await repo.register(
      firstName: ' Alex ',
      lastName: 'Morgan',
      username: 'alex_morgan',
      email: ' Alex@Example.com ',
      password: ' pass with spaces ',
      confirmPassword: ' pass with spaces ',
    );

    final body = backend.requests.single.body! as Map;
    expect(body['email'], 'alex@example.com');
    expect(body['firstName'], 'Alex');
    expect(body['password'], ' pass with spaces ');
    expect(timing.resendAfter, const Duration(seconds: 60));
    expect(await tokens.read(), isNull);
  });

  test('login saves the session tokens and returns the account', () async {
    backend.handler = (_) => (200, FakeBackend.ok(sessionData()));

    final account = await repo.login(
      identifier: 'alex_morgan',
      password: 'MisePassword123!',
    );

    expect(account.user.username, 'alex_morgan');
    expect(account.workspace.isHousehold, isFalse);
    expect((await tokens.read())?.accessToken, 'jwt-1');
  });

  test('login surfaces EMAIL_NOT_VERIFIED with the email', () async {
    backend.handler = (_) => (
      403,
      FakeBackend.fail(
        'EMAIL_NOT_VERIFIED',
        details: {'email': 'alex@example.com'},
      ),
    );

    await expectLater(
      repo.login(identifier: 'alex_morgan', password: 'x'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.detail('email'),
          'email',
          'alex@example.com',
        ),
      ),
    );
    expect(await tokens.read(), isNull);
  });

  test('verify email sends the code as a string', () async {
    backend.handler = (_) => (200, FakeBackend.ok(sessionData()));
    await repo.verifyEmail(email: 'alex@example.com', code: '048291');
    expect((backend.requests.single.body! as Map)['code'], '048291');
    expect(await tokens.read(), isNotNull);
  });

  test('password reset flow returns the token then clears sessions', () async {
    await tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    backend.handler = (req) => req.path.endsWith('verify-reset-otp')
        ? (200, FakeBackend.ok({'resetToken': 'f' * 64}))
        : (200, FakeBackend.ok({'passwordReset': true}));

    final resetToken = await repo.verifyResetCode(
      email: 'alex@example.com',
      code: '123456',
    );
    await repo.resetPassword(
      email: 'alex@example.com',
      resetToken: resetToken,
      password: 'NewMisePassword456!',
      confirmPassword: 'NewMisePassword456!',
    );

    expect(resetToken, hasLength(64));
    expect(await tokens.read(), isNull);
  });

  test('logout clears local tokens even when offline', () async {
    await tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    backend.offline = true;

    await repo.logout();

    expect(await tokens.read(), isNull);
  });
}
