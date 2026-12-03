import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/features/household/data/local_household_repository.dart';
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

void main() {
  group('Personal Use', () {
    testWidgets('shows the list without the claim section', (tester) async {
      await openListTab(tester);

      expect(find.text('Shopping List'), findsOneWidget);
      expect(find.text('Quick Shopping'), findsOneWidget);
      expect(find.text('TO BUY'), findsOneWidget);
      expect(find.text('ASSIGNED / CLAIMED'), findsNothing);
      expect(find.text('0.5 Kg'), findsOneWidget);
      expect(cardButton('Milk', 'Mark bought'), findsOneWidget);
      expect(find.text("I'll buy this"), findsNothing);
    });

    testWidgets('Mark bought moves the item to Purchased', (tester) async {
      final t = await openListTab(tester);
      final workspaceBefore = t.deps.session.account!.workspace.workspaceId;

      await scrollAndTap(tester, cardButton('Milk', 'Mark bought'));

      expect(find.text('PURCHASED — ADD TO PANTRY'), findsOneWidget);
      expect(find.text('Purchased by you'), findsOneWidget);
      expect(
        find.widgetWithText(MiseButton, 'Add details & save to Pantry'),
        findsOneWidget,
      );
      // Same workspace: buying never switches or touches the Pantry.
      expect(t.deps.session.account!.workspace.workspaceId, workspaceBefore);
    });

    testWidgets('quick add prefills the form and Save adds the item', (
      tester,
    ) async {
      await openListTab(tester);

      await tester.enterText(find.byType(TextField), 'Oil');
      await scrollAndTap(tester, find.widgetWithText(MiseButton, '+Add'));

      expect(find.text('Add Shopping Item'), findsOneWidget);
      expect(find.byType(MiseBottomBar), findsNothing);
      expect(find.text('Oil'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), '1');
      await scrollAndTap(tester, find.text('Liters'));
      await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Save'));

      expect(find.text('Shopping List'), findsOneWidget);
      expect(find.text('Oil added to Quick Shopping'), findsOneWidget);
      expect(
        find.descendant(of: shoppingCard('Oil'), matching: find.text('1 L')),
        findsOneWidget,
      );
    });

    testWidgets('the form requires a quantity; Cancel adds nothing', (
      tester,
    ) async {
      await openListTab(tester);
      await scrollAndTap(tester, find.widgetWithText(MiseButton, '+Add'));

      await tester.enterText(find.byType(TextFormField).first, 'Oil');
      await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Save'));
      expect(find.text('Quantity is required'), findsOneWidget);

      await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Cancel'));
      expect(find.text('Shopping List'), findsOneWidget);
      expect(shoppingCard('Oil'), findsNothing);
    });

    testWidgets('tapping a card edits it, and it can be removed', (
      tester,
    ) async {
      await openListTab(tester);

      await scrollAndTap(tester, find.text('Milk'));
      expect(find.text('Edit Shopping Item'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).at(1), '0.5');
      await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Save'));
      expect(find.text('Milk updated'), findsOneWidget);
      expect(find.text('0.5 L'), findsOneWidget);

      await scrollAndTap(tester, find.text('Milk'));
      await scrollAndTap(tester, find.text('Remove from list'));
      await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Remove'));
      expect(find.text('Milk removed from the list'), findsOneWidget);
      expect(shoppingCard('Milk'), findsNothing);
    });
  });

  group('Household', () {
    /// Alex is Admin of "Our Flat"; Sam has joined as Member.
    Future<void> withSam(TestDeps t) async {
      final households = t.deps.households;
      final sam = LocalHouseholdRepository.demoUsers.firstWhere(
        (u) => u.username == 'sam_mise',
      );
      await households.createHousehold(_me, 'Our Flat');
      await households.invite(_me, 'sam_mise');
      final invitation = (await households.load(sam)).incoming
          .firstWhere((i) => i.householdName == 'Our Flat');
      await households.respondToInvitation(sam, invitation.id, accept: true);
    }

    testWidgets('claim, then mark bought as the buyer', (tester) async {
      await openListTab(tester, setUp: withSam);

      expect(find.text('ASSIGNED / CLAIMED'), findsOneWidget);
      expect(find.text('No item is claimed yet.'), findsOneWidget);

      await scrollAndTap(tester, cardButton('Bread', "I'll buy this"));
      expect(find.text('Buyer: You'), findsOneWidget);

      await scrollAndTap(tester, cardButton('Bread', 'Mark bought'));
      expect(find.text('Purchased by you'), findsOneWidget);
    });

    testWidgets('the admin assigns a buyer from the members', (tester) async {
      await openListTab(tester, setUp: withSam);

      await scrollAndTap(
        tester,
        find.descendant(
          of: shoppingCard('Milk'),
          matching: find.text('Assign buyer'),
        ),
      );
      expect(find.text('Choose who will buy Milk.'), findsOneWidget);
      expect(find.text('You - Admin'), findsOneWidget);
      expect(find.text('Sam - Household member'), findsOneWidget);

      await scrollAndTap(tester, find.text('Sam - Household member'));
      await scrollAndTap(
        tester,
        find.widgetWithText(MiseButton, 'Assign buyer'),
      );

      expect(find.text('Buyer: Sam'), findsOneWidget);
      // Only Sam can mark it bought; the admin may reassign.
      expect(cardButton('Milk', 'Mark bought'), findsNothing);
      expect(
        find.descendant(
          of: shoppingCard('Milk'),
          matching: find.text('Reassign buyer'),
        ),
        findsOneWidget,
      );
    });
  });
}
