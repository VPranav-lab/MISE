import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/molecules/choice_chip_row.dart';

import '../../helpers/host.dart';

enum _Size { small, large }

void main() {
  testWidgets('reports the tapped value', (tester) async {
    _Size? picked;
    await tester.pumpWidget(
      host(
        ChoiceChipRow<_Size>(
          label: 'Size *',
          values: _Size.values,
          selected: _Size.small,
          labelOf: (s) => s.name,
          onSelected: (s) => picked = s,
        ),
      ),
    );

    expect(find.text('Size *'), findsOneWidget);
    await tester.tap(find.text('large'));
    expect(picked, _Size.large);
  });

  testWidgets('read-only when onSelected is null', (tester) async {
    await tester.pumpWidget(
      host(
        ChoiceChipRow<_Size>(
          label: 'Size',
          values: _Size.values,
          selected: _Size.small,
          labelOf: (s) => s.name,
          onSelected: null,
        ),
      ),
    );

    // Tapping a disabled chip must not throw.
    await tester.tap(find.text('large'), warnIfMissed: false);
    expect(find.text('large'), findsOneWidget);
  });
}
