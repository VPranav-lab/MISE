import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/shopping/models/plan_month.dart';
import 'package:mise/features/shopping/widgets/month_selector.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('shows the month and reports the previous and next months', (
    tester,
  ) async {
    final changes = <PlanMonth>[];
    await tester.pumpWidget(
      host(
        MonthSelector(month: const PlanMonth(2026, 12), onChanged: changes.add),
      ),
    );

    expect(find.text('December 2026'), findsOneWidget);

    await tester.tap(find.byTooltip('Next month'));
    await tester.tap(find.byTooltip('Previous month'));

    expect(changes, [const PlanMonth(2027, 1), const PlanMonth(2026, 11)]);
  });

  testWidgets('arrows are large enough to tap', (tester) async {
    await tester.pumpWidget(
      host(MonthSelector(month: const PlanMonth(2027, 1), onChanged: (_) {})),
    );

    final size = tester.getSize(find.byTooltip('Next month'));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });
}
