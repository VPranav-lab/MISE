import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/theme/mise_colors.dart';
import 'package:mise/widgets/organisms/mise_bottom_bar.dart';

import '../../helpers/host.dart';

void main() {
  group('MiseBottomBar', () {
    testWidgets('shows the four root tabs in the D2 order', (tester) async {
      await tester.pumpWidget(
        host(MiseBottomBar(currentIndex: 0, onSelected: (_) {})),
      );
      final labels = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .toList();
      expect(labels, ['Pantry', 'Recipes', 'List', 'Home']);
    });

    testWidgets('exactly one tab is selected', (tester) async {
      await tester.pumpWidget(
        host(MiseBottomBar(currentIndex: 2, onSelected: (_) {})),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('List')),
        containsSemantics(isButton: true, isSelected: true),
      );
      for (final other in ['Pantry', 'Recipes', 'Home']) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(other)),
          containsSemantics(isButton: true, isSelected: false),
        );
      }
      // The selected tile is the dark green one.
      final greenTiles = tester
          .widgetList<Material>(find.byType(Material))
          .where((m) => m.color == MiseColors.primary);
      expect(greenTiles, hasLength(1));
    });

    testWidgets('reports the tapped tab index', (tester) async {
      final tapped = <int>[];
      await tester.pumpWidget(
        host(MiseBottomBar(currentIndex: 0, onSelected: tapped.add)),
      );
      await tester.tap(find.text('Home'));
      await tester.tap(find.text('Recipes'));
      expect(tapped, [3, 1]);
    });
  });
}
