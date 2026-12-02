import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/session/session_controller.dart';
import 'package:mise/features/auth/data/auth_repository.dart';
import 'package:mise/features/auth/models/workspace_info.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';
import 'package:mise/widgets/organisms/mise_bottom_bar.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/test_app.dart';

/// Starts the app as a user who has just verified their email, so the
/// router shows the onboarding.
Future<TestDeps> _justVerified(WidgetTester tester) async {
  final t = createTestDependencies();
  t.backend.handler = (_) => (200, FakeBackend.ok({}));
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  await tester.runAsync(t.deps.session.restore);
  await settleNetwork(tester);
  t.deps.session.signedIn(
    AccountState.fromJson({
      'user': userJson(),
      'workspace': personalWorkspaceJson(),
    }),
    fromEmailVerification: true,
  );
  await settleNetwork(tester);
  return t;
}

void main() {
  testWidgets('shows the three options and the pending invitation', (
    tester,
  ) async {
    await _justVerified(tester);

    expect(find.text('How would you like to use MISE?'), findsOneWidget);
    expect(find.text('Create a household'), findsOneWidget);
    expect(find.text('Join a household'), findsOneWidget);
    expect(find.text('Personal use'), findsOneWidget);
    // The demo invitation from Kane (local repository).
    expect(find.text('1 invitation waiting'), findsOneWidget);
    expect(find.byType(MiseBottomBar), findsNothing);
  });

  testWidgets('Personal use enters the private Pantry', (tester) async {
    final t = await _justVerified(tester);

    await tester.tap(find.text('Personal use'));
    await settleNetwork(tester);

    expect(find.text('My Pantry'), findsOneWidget);
    expect(find.byType(MiseBottomBar), findsOneWidget);
    expect(t.deps.session.needsOnboarding, isFalse);
    expect(t.deps.session.account!.workspace.isHousehold, isFalse);
  });

  group('Create a household', () {
    testWidgets('the name is required', (tester) async {
      await _justVerified(tester);
      await tester.tap(find.text('Create a household'));
      await settleNetwork(tester);

      await tester.tap(find.widgetWithText(MiseButton, 'Create household'));
      await settleNetwork(tester);

      expect(find.text('Enter a household name.'), findsOneWidget);
    });

    testWidgets('the creator becomes Admin and enters the Pantry', (
      tester,
    ) async {
      final t = await _justVerified(tester);
      await tester.tap(find.text('Create a household'));
      await settleNetwork(tester);

      await tester.enterText(find.byType(TextField), '  Our Flat ');
      await tester.tap(find.widgetWithText(MiseButton, 'Create household'));
      await settleNetwork(tester);

      expect(find.text('My Pantry'), findsOneWidget);
      final workspace = t.deps.session.account!.workspace;
      expect(workspace.household!.name, 'Our Flat');
      expect(workspace.household!.role, HouseholdRole.admin);
      expect(t.deps.session.needsOnboarding, isFalse);
    });

    testWidgets('Back returns to the three options', (tester) async {
      await _justVerified(tester);
      await tester.tap(find.text('Create a household'));
      await settleNetwork(tester);

      await tester.tap(find.text('Back'));
      await settleNetwork(tester);

      expect(find.text('How would you like to use MISE?'), findsOneWidget);
    });
  });

  group('Join a household', () {
    testWidgets('accepting makes the user a Member and enters the Pantry', (
      tester,
    ) async {
      final t = await _justVerified(tester);
      await tester.tap(find.text('Join a household'));
      await settleNetwork(tester);

      expect(find.text('Paradise Household'), findsOneWidget);
      expect(find.text('Invited by Kane Walker (@kane_mise)'), findsOneWidget);

      await tester.tap(find.widgetWithText(MiseButton, 'Accept'));
      await settleNetwork(tester);

      expect(find.text('My Pantry'), findsOneWidget);
      final workspace = t.deps.session.account!.workspace;
      expect(workspace.household!.name, 'Paradise Household');
      expect(workspace.household!.role, HouseholdRole.member);
    });

    testWidgets('declining shows the empty state and stays in onboarding', (
      tester,
    ) async {
      final t = await _justVerified(tester);
      await tester.tap(find.text('Join a household'));
      await settleNetwork(tester);

      await tester.tap(find.widgetWithText(MiseButton, 'Decline'));
      await settleNetwork(tester);

      expect(find.text('No invitations yet'), findsOneWidget);
      expect(find.textContaining('@alex_morgan, then'), findsOneWidget);
      expect(t.deps.session.needsOnboarding, isTrue);
      expect(t.deps.session.account!.workspace.isHousehold, isFalse);

      await tester.tap(find.text('Back'));
      await settleNetwork(tester);
      expect(find.text('1 invitation waiting'), findsNothing);
    });
  });

  testWidgets('Log out asks for confirmation, then signs out', (tester) async {
    final t = await _justVerified(tester);

    await tester.tap(find.text('Log out'));
    await settleNetwork(tester);
    expect(find.text('Log out of MISE?'), findsOneWidget);

    await tester.tap(find.widgetWithText(MiseButton, 'Log out'));
    await settleNetwork(tester);

    expect(t.deps.session.status, SessionStatus.signedOut);
    expect(find.text('How would you like to use MISE?'), findsNothing);
  });
}
