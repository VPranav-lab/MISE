import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/shopping/widgets/monthly_summary_card.dart';

import '../../helpers/host.dart';

void main() {
  const summary = (
    planned: 3,
    bought: 1,
    remaining: 2,
    unassigned: 1,
    essentialsLeft: 1,
  );

  testWidgets('household: who still needs a buyer', (tester) async {
    await tester.pumpWidget(
      host(const MonthlySummaryCard(summary: summary, personal: false)),
    );

    expect(find.text('3 planned items'), findsOneWidget);
    expect(
      find.text('1 needs a buyer · 1 essential left · 1 bought'),
      findsOneWidget,
    );
  });

  testWidgets('personal: what is left to buy', (tester) async {
    await tester.pumpWidget(
      host(const MonthlySummaryCard(summary: summary, personal: true)),
    );

    expect(find.text('2 to buy · 1 essential left · 1 bought'), findsOneWidget);
    expect(find.textContaining('buyer'), findsNothing);
  });

  testWidgets('an empty month says so', (tester) async {
    const empty = (
      planned: 0,
      bought: 0,
      remaining: 0,
      unassigned: 0,
      essentialsLeft: 0,
    );
    await tester.pumpWidget(
      host(const MonthlySummaryCard(summary: empty, personal: true)),
    );

    expect(find.text('0 planned items'), findsOneWidget);
    expect(find.text('Nothing planned for this month yet.'), findsOneWidget);
  });

  test('singular and plural', () {
    expect(MonthlySummaryCard.plannedLabel(1), '1 planned item');
    expect(MonthlySummaryCard.plannedLabel(2), '2 planned items');
  });
}
