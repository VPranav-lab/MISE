import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/atoms/status_badge.dart';
import 'package:mise/widgets/molecules/pantry_item_card.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('shows item details and changes the quantity', (tester) async {
    double? quantity;
    await tester.pumpWidget(
      host(
        PantryItemCard(
          name: 'Eggs',
          details: 'Fridge · Min 3',
          expiry: 'Expires in 5 days',
          badge: const StatusBadge.lowStock(),
          quantity: 2,
          onQuantityChanged: (v) => quantity = v,
        ),
      ),
    );

    expect(find.text('Eggs'), findsOneWidget);
    expect(find.text('Fridge · Min 3'), findsOneWidget);
    expect(find.text('Expires in 5 days'), findsOneWidget);
    expect(find.text('Low Stock'), findsOneWidget);

    // The stepper's buttons are labelled with the item name.
    await tester.tap(find.byTooltip('Increase Eggs'));
    expect(quantity, 3);
  });

  testWidgets('hides the expiry line when there is none', (tester) async {
    await tester.pumpWidget(
      host(
        PantryItemCard(
          name: 'Rice',
          details: 'Cupboard · Min 2 Kg',
          quantity: 4,
          onQuantityChanged: (_) {},
        ),
      ),
    );
    expect(find.textContaining('Expires'), findsNothing);
  });
}
