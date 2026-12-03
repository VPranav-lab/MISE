import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/features/pantry/data/product_lookup.dart';
import 'package:mise/features/pantry/widgets/barcode_result_dialog.dart';

import '../../helpers/host.dart';

const _milk = ProductInfo(barcode: '1', name: 'Whole milk', packageSize: '1L');

Future<List<BarcodeResultAction?>> _open(
  WidgetTester tester,
  Future<BarcodeResultAction?> Function(BuildContext) show,
) async {
  final results = <BarcodeResultAction?>[];
  await tester.pumpWidget(
    host(
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await show(context)),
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
  testWidgets('product found offers use or scan again', (tester) async {
    final results = await _open(
      tester,
      (c) => showProductFoundDialog(c, _milk),
    );
    expect(find.text('Whole milk'), findsOneWidget);
    expect(find.text('Barcode recognised'), findsOneWidget);
    expect(
      find.textContaining('expiry date printed on the package'),
      findsOneWidget,
    );

    await tester.tap(find.text('Use this product'));
    await tester.pumpAndSettle();
    expect(results, [BarcodeResultAction.useProduct]);
  });

  testWidgets('unknown product offers manual entry', (tester) async {
    final results = await _open(tester, showProductNotFoundDialog);
    await tester.tap(find.text('Enter by hand'));
    await tester.pumpAndSettle();
    expect(results, [BarcodeResultAction.enterManually]);
  });
}
