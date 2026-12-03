import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/widgets/molecules/ingredient_row.dart';

import '../../helpers/host.dart';

void main() {
  testWidgets('shows In pantry or Missing', (tester) async {
    await tester.pumpWidget(
      host(
        const Column(
          children: [
            IngredientRow(name: 'Eggs', amount: '2 pieces', inPantry: true),
            IngredientRow(
              name: 'Oil',
              amount: '2 tablespoons',
              inPantry: false,
            ),
          ],
        ),
      ),
    );
    expect(find.text('In pantry'), findsOneWidget);
    expect(find.text('Missing'), findsOneWidget);
    expect(find.text('2 tablespoons'), findsOneWidget);
  });
}
