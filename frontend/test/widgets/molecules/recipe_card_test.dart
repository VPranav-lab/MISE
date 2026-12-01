import 'package:flutter_test/flutter_test.dart';
import 'package:mise/widgets/molecules/recipe_card.dart';

import '../../helpers/host.dart';

RecipeCard _card({
  required void Function() onView,
  void Function()? onAddMissing,
  void Function()? onPressStart,
  void Function()? onPressEnd,
}) => RecipeCard(
  title: 'Spinach & Egg Omelette',
  meta: '20 Min · Easy',
  availability: 'Uses 2 pantry items',
  reason: 'uses ingredients you have',
  onView: onView,
  onAddMissing: onAddMissing,
  onLongPressStart: onPressStart == null ? null : (_) => onPressStart(),
  onLongPressEnd: onPressEnd == null ? null : (_) => onPressEnd(),
);

void main() {
  testWidgets('explains the suggestion and opens the recipe', (tester) async {
    var views = 0;
    await tester.pumpWidget(host(_card(onView: () => views++)));

    expect(
      find.text('Why suggested: uses ingredients you have'),
      findsOneWidget,
    );
    expect(find.text('Add missing items'), findsNothing);
    await tester.tap(find.text('View recipe'));
    expect(views, 1);
  });

  testWidgets('offers "Add missing items" only when given', (tester) async {
    var added = 0;
    await tester.pumpWidget(
      host(_card(onView: () {}, onAddMissing: () => added++)),
    );
    await tester.tap(find.text('Add missing items'));
    expect(added, 1);
  });

  testWidgets('long press starts and ends a preview', (tester) async {
    final events = <String>[];
    await tester.pumpWidget(
      host(
        _card(
          onView: () => events.add('view'),
          onPressStart: () => events.add('start'),
          onPressEnd: () => events.add('end'),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Spinach & Egg Omelette')),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(events, ['start']);
    await gesture.up();
    expect(events, ['start', 'end']);
  });
}
