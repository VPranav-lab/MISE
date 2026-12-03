import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/features/shopping/models/plan_month.dart';
import 'package:mise/widgets/atoms/mise_button.dart';
import 'package:mise/widgets/organisms/mise_bottom_bar.dart';

import '../../helpers/shopping_app.dart';

/// Opens the List tab, then the Monthly Plan from the selector.
Future<void> _openPlan(WidgetTester tester) async {
  await openListTab(tester);
  await scrollAndTap(tester, find.text('Monthly Plan'));
}

void main() {
  // The local repository seeds this month and next month with the D2
  // examples: Bread 0.5 Kg Essential and Onions 3 Kg Optional.
  final thisMonth = PlanMonth.of(DateTime.now());

  testWidgets('the selector opens this month\'s plan above the tab bar', (
    tester,
  ) async {
    await _openPlan(tester);

    expect(find.text('Monthly Shopping Plan'), findsOneWidget);
    expect(find.byType(MiseBottomBar), findsNothing);
    expect(find.text(thisMonth.label), findsOneWidget);
    expect(find.text('2 planned items'), findsOneWidget);
    expect(find.text('2 to buy · 1 essential left · 0 bought'), findsOneWidget);
    expect(find.text('0.5 Kg · Essential'), findsOneWidget);
    expect(find.text('3 Kg · Optional'), findsOneWidget);

    await scrollAndTap(tester, find.text('Back to Shopping List'));
    expect(find.text('Shopping List'), findsOneWidget);
    expect(find.byType(MiseBottomBar), findsOneWidget);
  });

  testWidgets('changing month shows that month\'s own items', (tester) async {
    await _openPlan(tester);

    await scrollAndTap(tester, find.byTooltip('Next month'));
    expect(find.text(thisMonth.next.label), findsOneWidget);
    expect(find.text('2 planned items'), findsOneWidget);

    await scrollAndTap(tester, find.byTooltip('Next month'));
    expect(find.text(thisMonth.next.next.label), findsOneWidget);
    expect(find.text('0 planned items'), findsOneWidget);
    expect(find.text('Nothing to buy right now.'), findsOneWidget);
  });

  testWidgets('adding an item keeps its month and priority', (tester) async {
    await _openPlan(tester);

    await tester.enterText(find.byType(TextField), 'Rice');
    await scrollAndTap(tester, find.widgetWithText(MiseButton, '+Add'));

    expect(find.text('Add Shopping Item'), findsOneWidget);
    expect(find.text(thisMonth.label), findsOneWidget);
    expect(find.text('Priority *'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(1), '1');
    await scrollAndTap(tester, find.text('Kg'));
    await scrollAndTap(tester, find.text('Optional'));
    await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Save'));

    expect(find.text('Monthly Shopping Plan'), findsOneWidget);
    expect(find.text('Rice added to Monthly Plan'), findsOneWidget);
    expect(find.text('3 planned items'), findsOneWidget);
    expect(find.text('1 Kg · Optional'), findsOneWidget);

    // Another month's plan does not show it.
    await scrollAndTap(tester, find.byTooltip('Next month'));
    expect(shoppingCard('Rice'), findsNothing);
  });

  testWidgets('mark bought, then save to Pantry, leaves the plan', (
    tester,
  ) async {
    await _openPlan(tester);

    await scrollAndTap(tester, cardButton('Onions', 'Mark bought'));
    expect(find.text('PURCHASED — ADD TO PANTRY'), findsOneWidget);
    expect(find.text('2 planned items'), findsOneWidget);
    expect(find.text('1 to buy · 1 essential left · 1 bought'), findsOneWidget);

    await scrollAndTap(
      tester,
      cardButton('Onions', 'Add details & save to Pantry'),
    );
    expect(find.text('Save to Pantry'), findsOneWidget);
    expect(find.text('Back to Monthly Plan'), findsOneWidget);

    await scrollAndTap(tester, find.text('Cupboard'));
    await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Save'));

    expect(find.text('Monthly Shopping Plan'), findsOneWidget);
    expect(find.textContaining('Onions'), findsOneWidget, reason: 'banner');
    expect(shoppingCard('Onions'), findsNothing);
    // Still counted as bought this month.
    expect(find.text('1 to buy · 1 essential left · 1 bought'), findsOneWidget);
  });

  testWidgets('Quick list: the restock form completes the task', (
    tester,
  ) async {
    await openListTab(tester);

    await scrollAndTap(tester, cardButton('Milk', 'Mark bought'));
    await scrollAndTap(
      tester,
      cardButton('Milk', 'Add details & save to Pantry'),
    );
    expect(find.text('Back to Shopping List'), findsOneWidget);

    await scrollAndTap(tester, find.widgetWithText(MiseButton, 'Save'));

    expect(find.text('Shopping List'), findsOneWidget);
    expect(shoppingCard('Milk'), findsNothing);
    expect(find.text('PURCHASED — ADD TO PANTRY'), findsNothing);
  });
}
