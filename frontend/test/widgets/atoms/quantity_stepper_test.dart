import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/atoms/quantity_stepper.dart';

import '../../helpers/host.dart';

void main() {
  group('QuantityStepper', () {
    testWidgets('increments and decrements by one', (tester) async {
      double? received;
      await tester.pumpWidget(
        host(QuantityStepper(value: 2, onChanged: (v) => received = v)),
      );
      await tester.tap(find.byTooltip('Decrease Quantity'));
      expect(received, 1);
      await tester.tap(find.byTooltip('Increase Quantity'));
      expect(received, 3);
    });

    testWidgets('cannot go below zero', (tester) async {
      double? received;
      await tester.pumpWidget(
        host(QuantityStepper(value: 0, onChanged: (v) => received = v)),
      );
      await tester.tap(find.byTooltip('Decrease Quantity'));
      expect(received, isNull);
    });

    testWidgets('clamps fractional values instead of going negative', (
      tester,
    ) async {
      double? received;
      await tester.pumpWidget(
        host(QuantityStepper(value: 0.5, onChanged: (v) => received = v)),
      );
      expect(find.text('0.5'), findsOneWidget);
      await tester.tap(find.byTooltip('Decrease Quantity'));
      expect(received, 0);
    });

    test('formats whole and fractional numbers', () {
      expect(QuantityStepper.format(2), '2');
      expect(QuantityStepper.format(0.5), '0.5');
      expect(QuantityStepper.format(1.25), '1.25');
    });
  });
}
