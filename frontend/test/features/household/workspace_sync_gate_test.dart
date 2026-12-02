import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/main.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/test_app.dart';

void main() {
  testWidgets(
    'at launch a household member is moved to the household workspace',
    (tester) async {
      final t = createTestDependencies();
      // The user (id 1) created a household during an earlier session.
      final me = HouseholdUser(
        id: '1',
        username: 'alex_morgan',
        firstName: 'Alex',
        lastName: 'Morgan',
      );
      await tester.runAsync(
        () => t.deps.households.createHousehold(me, 'Our Flat'),
      );
      await t.tokens.write(
        const TokenPair(accessToken: 'a', refreshToken: 'r'),
      );
      // The backend still answers "personal": it does not know households.
      t.backend.handler = (_) => (
        200,
        FakeBackend.ok({
          'user': userJson(),
          'workspace': personalWorkspaceJson(),
        }),
      );

      await tester.pumpWidget(MiseApp(dependencies: t.deps));
      await tester.runAsync(t.deps.session.restore);
      await settleNetwork(tester);

      final workspace = t.deps.session.account!.workspace;
      expect(workspace.isHousehold, isTrue);
      expect(workspace.household!.name, 'Our Flat');
      expect(workspace.household!.isAdmin, isTrue);
      expect(workspace.personalWorkspaceId, '1');
      expect(find.text('My Pantry'), findsOneWidget);
    },
  );

  testWidgets('a personal user stays in the personal workspace', (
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
    await tester.runAsync(t.deps.session.restore);
    await settleNetwork(tester);

    expect(t.deps.session.account!.workspace.isHousehold, isFalse);
    expect(t.deps.session.account!.workspace.workspaceId, '1');
    expect(find.text('My Pantry'), findsOneWidget);
  });
}
