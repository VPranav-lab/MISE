import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/router/app_routes.dart';
import 'package:mise/features/home/screens/home_screen.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/widgets/atoms/mise_button.dart';
import 'package:mise/widgets/organisms/mise_bottom_bar.dart';

import '../../helpers/shopping_app.dart';
import '../../helpers/test_app.dart';

const _me = HouseholdUser(
  id: '1',
  username: 'alex_morgan',
  firstName: 'Alex',
  lastName: 'Morgan',
);

/// Scrolls Home down until [finder] is on screen. The list is lazy and
/// builds a little beyond the screen, so "built" is not enough:
/// `hitTestable()` waits until it can really be tapped. The SMS text field
/// is a horizontal Scrollable too, so the vertical list is named.
/// A negative [delta] scrolls back up.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 100,
}) => tester.scrollUntilVisible(
  finder.hitTestable(),
  delta,
  scrollable: find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first,
);

/// Scrolls Home to [finder], taps it and waits for storage.
Future<void> _tapOnHome(WidgetTester tester, Finder finder) async {
  await _scrollTo(tester, finder);
  await tester.tap(finder);
  await settleNetwork(tester);
}

void main() {
  group('Personal Use card', () {
    testWidgets('replaces the household card and lists received invitations', (
      tester,
    ) async {
      await openAppTab(tester, 'Home');

      await _scrollTo(tester, find.text('Paradise Household'));
      expect(find.text('PERSONAL USE'), findsOneWidget);
      expect(find.text('Create Household'), findsOneWidget);
      expect(find.text('Join Household'), findsOneWidget);
      expect(find.text('YOUR INVITATIONS'), findsOneWidget);
      // The demo invitation from Kane (local repository).
      expect(find.text('1 pending'), findsOneWidget);
      expect(find.textContaining('Invited by Kane'), findsOneWidget);
      expect(find.text('Manage Household'), findsNothing);
    });

    testWidgets('Accept joins the household and shows its card', (
      tester,
    ) async {
      final t = await openAppTab(tester, 'Home');

      await _tapOnHome(tester, find.widgetWithText(MiseButton, 'Accept'));

      expect(find.text('You joined Paradise Household.'), findsOneWidget);
      expect(t.deps.session.account!.workspace.isHousehold, isTrue);
      await _scrollTo(tester, find.text('Manage Household'));
      expect(find.text('YOUR HOUSEHOLD'), findsOneWidget);
      // Kane (Admin), demo Alex and the user.
      expect(find.text('Member · 3 members'), findsOneWidget);
      expect(find.text('PERSONAL USE'), findsNothing);
      // The overview at the top now covers the household.
      await _scrollTo(tester, find.text('HOUSEHOLD OVERVIEW'), delta: -100);
    });

    testWidgets('Decline removes the invitation and stays personal', (
      tester,
    ) async {
      final t = await openAppTab(tester, 'Home');

      await _tapOnHome(tester, find.widgetWithText(MiseButton, 'Decline'));

      expect(find.text('Invitation declined.'), findsOneWidget);
      expect(find.text('1 pending'), findsNothing);
      expect(find.textContaining('No pending invitations'), findsOneWidget);
      expect(find.textContaining('@alex_morgan'), findsOneWidget);
      expect(t.deps.session.account!.workspace.isHousehold, isFalse);
    });

    testWidgets('Create Household makes the user Admin and returns Home', (
      tester,
    ) async {
      final t = await openAppTab(tester, 'Home');

      await _tapOnHome(tester, find.text('Create Household'));
      expect(find.text('Create a household'), findsOneWidget);
      expect(find.byType(MiseBottomBar), findsNothing);

      await tester.enterText(find.byType(TextField), 'Our Flat');
      await scrollAndTap(
        tester,
        find.widgetWithText(MiseButton, 'Create household'),
      );

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(t.deps.session.account!.workspace.household?.name, 'Our Flat');
      await _scrollTo(tester, find.text('Manage Household'));
      expect(find.text('Our Flat'), findsOneWidget);
      expect(find.text('Admin · 1 member'), findsOneWidget);
    });

    testWidgets('Join Household opens the invitations, Back returns Home', (
      tester,
    ) async {
      await openAppTab(tester, 'Home');

      await _tapOnHome(tester, find.text('Join Household'));
      expect(find.text('Join a household'), findsOneWidget);
      expect(find.text('Invitations sent to @alex_morgan.'), findsOneWidget);

      await scrollAndTap(tester, find.text('Back to Home'));
      expect(find.text('Join a household'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a personal user cannot open Household Management', (
      tester,
    ) async {
      await openAppTab(tester, 'Home');

      GoRouter.of(tester.element(find.byType(HomeScreen)))
          .push(AppRoutes.householdManagement);
      await settleNetwork(tester);

      expect(find.text('MEMBERS'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  group('Household card', () {
    Future<void> openAsAdmin(WidgetTester tester) => openAppTab(
      tester,
      'Home',
      setUp: (t) => t.deps.households.createHousehold(_me, 'Our Flat'),
    );

    testWidgets('shows the name, the role and the member count', (
      tester,
    ) async {
      await openAsAdmin(tester);

      await _scrollTo(tester, find.text('Manage Household'));
      expect(find.text('Our Flat'), findsOneWidget);
      expect(find.text('Admin · 1 member'), findsOneWidget);
      expect(find.text('PERSONAL USE'), findsNothing);
      expect(find.text('YOUR INVITATIONS'), findsNothing);
    });

    testWidgets('Manage Household lists the members with their role', (
      tester,
    ) async {
      await openAsAdmin(tester);

      await _tapOnHome(tester, find.text('Manage Household'));

      expect(find.byType(MiseBottomBar), findsNothing);
      expect(find.text('Our Flat'), findsOneWidget);
      expect(find.text('1 member'), findsOneWidget);
      expect(find.text('Alex Morgan (You)'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);

      await scrollAndTap(tester, find.text('Back to Home'));
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('a household member cannot open Create Household', (
      tester,
    ) async {
      await openAsAdmin(tester);

      GoRouter.of(tester.element(find.byType(HomeScreen)))
          .push(AppRoutes.createHousehold);
      await settleNetwork(tester);

      expect(find.text('Create a household'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
