import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/features/home/screens/home_screen.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/features/pantry/pantry_controller.dart';
import 'package:mise/features/shopping/models/plan_month.dart';
import 'package:mise/widgets/atoms/mise_button.dart';
import 'package:provider/provider.dart';

import '../../helpers/shopping_app.dart';
import '../../helpers/test_app.dart';

const _me = HouseholdUser(
  id: '1',
  username: 'alex_morgan',
  firstName: 'Alex',
  lastName: 'Morgan',
);

/// Next month's label, as Home computes it from today.
String get _nextMonth => PlanMonth.of(DateTime.now()).next.label;

void main() {
  group('Personal Use', () {
    testWidgets('shows counts and alerts from the real pantry and plan', (
      tester,
    ) async {
      await openAppTab(tester, 'Home');

      expect(find.textContaining('· Alex'), findsOneWidget);
      // Demo pantry: 5 items, Eggs low, Spinach (tomorrow) and Milk expiring.
      expect(find.text('PANTRY OVERVIEW'), findsOneWidget);
      expect(find.text('5 pantry items'), findsOneWidget);
      expect(find.text('1 low-stock · 2 expiring soon'), findsOneWidget);
      expect(find.text('Low on Eggs'), findsOneWidget);
      expect(find.text('Spinach: expires tomorrow · 1 more'), findsOneWidget);
      // Demo plan of next month: Bread and Onions, nothing bought.
      expect(find.text('$_nextMonth · 2 items planned'), findsOneWidget);
      expect(find.text('2 items still to buy'), findsOneWidget);
      // The list is lazy: scroll down to build the SMS card.
      await tester.scrollUntilVisible(find.text('Add Number'), 300);
      expect(find.text('NOTIFICATION SETTINGS'), findsOneWidget);
      expect(find.text('SMS alerts'), findsOneWidget);
    });

    testWidgets('Low stock "View pantry" opens the filtered Pantry', (
      tester,
    ) async {
      await openAppTab(tester, 'Home');

      final lowStockLink = find.descendant(
        of: find.ancestor(
          of: find.text('Low stock'),
          matching: find.byType(Column),
        ),
        matching: find.text('View pantry'),
      );
      await scrollAndTap(tester, lowStockLink.first);

      expect(find.text('LOW STOCK'), findsOneWidget);
      expect(find.text('Eggs'), findsOneWidget);
      expect(find.text('Rice'), findsNothing);
    });

    testWidgets('Open plan shows next month\'s plan', (tester) async {
      await openAppTab(tester, 'Home');

      await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Open plan'));

      expect(find.text('Monthly Shopping Plan'), findsOneWidget);
      expect(find.text(_nextMonth), findsOneWidget);
    });

    testWidgets('the gear opens Account Settings and Back returns Home', (
      tester,
    ) async {
      await openAppTab(tester, 'Home');

      await scrollAndTap(tester, find.byTooltip('Account settings'));
      expect(find.text('Account Settings'), findsOneWidget);
      expect(find.text('@alex_morgan'), findsOneWidget);

      await scrollAndTap(tester, find.text('Back to Home'));
      expect(find.text('Account Settings'), findsNothing);
      expect(find.text('NEEDS ATTENTION'), findsOneWidget);
    });

    testWidgets('Pantry changes show on Home at once', (tester) async {
      await openAppTab(tester, 'Home');
      expect(find.text('5 pantry items'), findsOneWidget);

      // The same controller the Pantry tab uses.
      final pantry = tester
          .element(find.byType(HomeScreen))
          .read<PantryController>();
      await tester.runAsync(() => pantry.changeQuantity('demo-rice', 1));
      await settleNetwork(tester);

      expect(find.text('2 low-stock · 2 expiring soon'), findsOneWidget);
      expect(find.text('Low on Eggs and Rice'), findsOneWidget);
    });
  });

  testWidgets('a household shows its overview and who still needs a buyer', (
    tester,
  ) async {
    await openAppTab(
      tester,
      'Home',
      setUp: (t) => t.deps.households.createHousehold(_me, 'Our Flat'),
    );

    expect(find.text('HOUSEHOLD OVERVIEW'), findsOneWidget);
    expect(find.text('2 items still need a buyer'), findsOneWidget);
  });
}
