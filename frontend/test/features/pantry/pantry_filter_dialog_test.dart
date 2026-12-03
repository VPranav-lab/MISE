import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/features/pantry/pantry_controller.dart';
import 'package:mise/features/pantry/widgets/pantry_filter_dialog.dart';

import '../../helpers/host.dart';

Future<List<PantryFilter?>> _open(WidgetTester tester) async {
  final results = <PantryFilter?>[];
  await tester.pumpWidget(
    host(
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(
            await showPantryFilterDialog(context, current: PantryFilter.all),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  testWidgets('choosing a chip returns that filter', (tester) async {
    final results = await _open(tester);
    expect(find.text('Filter pantry items'), findsOneWidget);
    await tester.tap(find.text('Low stock'));
    await tester.pumpAndSettle();
    expect(results, [PantryFilter.lowStock]);
  });

  testWidgets('closing returns null', (tester) async {
    final results = await _open(tester);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(results, [null]);
  });
}
