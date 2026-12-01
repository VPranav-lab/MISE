import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';

import 'helpers/auth_fixtures.dart';
import 'helpers/fake_backend.dart';
import 'helpers/test_app.dart';

void main() {
  testWidgets('without a session the app ends on Welcome', (tester) async {
    final t = createTestDependencies();
    await tester.pumpWidget(MiseApp(dependencies: t.deps));
    expect(find.byType(MiseApp), findsOneWidget);

    // Real network futures (Dio) need real time, not the test's fake clock.
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
  });

  testWidgets('a stored valid session goes straight into the app', (
    tester,
  ) async {
    final t = createTestDependencies();
    await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    t.backend.handler = (_) => (
      200,
      FakeBackend.ok({
        'user': userJson(),
        'workspace': personalWorkspaceJson(),
      }),
    );
    await tester.pumpWidget(MiseApp(dependencies: t.deps));

    // Real network futures (Dio) need real time, not the test's fake clock.
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    expect(find.text('My Pantry'), findsOneWidget);
  });

  testWidgets('offline at launch shows Try again, not Welcome', (tester) async {
    final t = createTestDependencies();
    await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    t.backend.offline = true;
    await tester.pumpWidget(MiseApp(dependencies: t.deps));

    // Real network futures (Dio) need real time, not the test's fake clock.
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    expect(find.text("Can't reach MISE"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('logging out returns to Welcome', (tester) async {
    final t = createTestDependencies();
    await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    t.backend.handler = (req) => req.path.endsWith('/logout')
        ? (200, FakeBackend.ok({'loggedOut': true}))
        : (
            200,
            FakeBackend.ok({
              'user': userJson(),
              'workspace': personalWorkspaceJson(),
            }),
          );
    await tester.pumpWidget(MiseApp(dependencies: t.deps));
    // Real network futures (Dio) need real time, not the test's fake clock.
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Developer menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Create account'), findsOneWidget);
    expect(await t.tokens.read(), isNull);
  });
}
