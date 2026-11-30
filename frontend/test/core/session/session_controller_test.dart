import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/session_controller.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/features/auth/data/auth_repository.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';

void main() {
  late InMemoryTokenStorage tokens;
  late FakeBackend backend;
  late SessionController session;
  late int notifications;

  setUp(() {
    tokens = InMemoryTokenStorage();
    backend = FakeBackend((_) => (200, FakeBackend.ok({})));
    final api = ApiClient(
      baseUrl: 'http://test',
      tokens: tokens,
      dio: Dio()..httpClientAdapter = backend,
    );
    session = SessionController(AuthRepository(api: api, tokens: tokens));
    api.onSessionExpired = session.sessionExpired;
    notifications = 0;
    session.addListener(() => notifications++);
  });

  test('starts unknown', () {
    expect(session.status, SessionStatus.unknown);
  });

  test('restore with a valid session signs in', () async {
    await tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    backend.handler = (_) => (
      200,
      FakeBackend.ok({
        'user': userJson(),
        'workspace': personalWorkspaceJson(),
      }),
    );

    await session.restore();

    expect(session.status, SessionStatus.signedIn);
    expect(session.account?.user.username, 'alex_morgan');
    expect(notifications, 1);
  });

  test('restore without tokens signs out without calling the server', () async {
    backend.offline = true;
    await session.restore();
    expect(session.status, SessionStatus.signedOut);
    expect(backend.requests, isEmpty);
  });

  test('restore while offline keeps the tokens', () async {
    await tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    backend.offline = true;

    await session.restore();

    expect(session.status, SessionStatus.unreachable);
    expect(await tokens.read(), isNotNull);
  });

  test('an expired session reported by the API signs out', () async {
    session.signedIn(
      AccountState.fromJson({
        'user': userJson(),
        'workspace': personalWorkspaceJson(),
      }),
    );
    await tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    backend.handler = (_) => (401, FakeBackend.fail('INVALID_SESSION'));

    await expectLater(session.refreshAccount(), throwsA(anything));

    expect(session.status, SessionStatus.signedOut);
    expect(session.account, isNull);
  });

  test('email verification leads to onboarding until completed', () {
    final account = AccountState.fromJson({
      'user': userJson(),
      'workspace': personalWorkspaceJson(),
    });

    session.signedIn(account, fromEmailVerification: true);
    expect(session.needsOnboarding, isTrue);

    session.onboardingCompleted(account);
    expect(session.needsOnboarding, isFalse);
    expect(session.status, SessionStatus.signedIn);
  });

  test('logout clears the account and the tokens', () async {
    await tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    session.signedIn(
      AccountState.fromJson({
        'user': userJson(),
        'workspace': personalWorkspaceJson(),
      }),
    );

    await session.logout();

    expect(session.status, SessionStatus.signedOut);
    expect(await tokens.read(), isNull);
    expect(backend.requests.single.path, '/api/auth/logout');
  });
}
