import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/atoms/mise_chip.dart';

import '../../helpers/host.dart';

void main() {
  group('MiseChip', () {
    testWidgets('reports taps and exposes its selected state', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        host(MiseChip(label: 'Kg', selected: true, onTap: () => taps++)),
      );
      await tester.tap(find.text('Kg'));
      expect(taps, 1);
      expect(
        tester.getSemantics(find.text('Kg')),
        matchesSemantics(
          isButton: true,
          isSelected: true,
          hasSelectedState: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
          isFocusable: true,
          hasFocusAction: true,
          label: 'Kg',
        ),
      );
    });
  });
}
