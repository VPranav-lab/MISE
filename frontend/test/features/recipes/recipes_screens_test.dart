import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/router/app_routes.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/test_app.dart';

Future<TestDeps> _openRecipes(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final t = createTestDependencies();
  await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
  t.backend.handler = (_) => (
    200,
    FakeBackend.ok({'user': userJson(), 'workspace': personalWorkspaceJson()}),
  );
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  await tester.runAsync(t.deps.session.restore);
  await settleNetwork(tester);
  t.deps.router.go(AppRoutes.recipes);
  await settleNetwork(tester);
  return t;
}

void main() {
  testWidgets('suggestions are ranked and explained', (tester) async {
    await _openRecipes(tester);

    // Screen title + bottom bar tab label.
    expect(find.text('Recipes'), findsNWidgets(2));
    expect(find.text('Spinach & Egg Omelette'), findsOneWidget);
    expect(
      // Omelette and pasta both use the spinach and milk that expire soon.
      find.text('Why suggested: uses spinach and milk before they expire'),
      findsNWidgets(2),
    );
    final omelette = tester.getTopLeft(find.text('Spinach & Egg Omelette'));
    final pasta = tester.getTopLeft(find.text('Creamy Spinach Pasta'));
    expect(omelette.dy, lessThan(pasta.dy));
  });

  testWidgets('In my pantry filter hides recipes with missing items', (
    tester,
  ) async {
    await _openRecipes(tester);
    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In my pantry').last);
    await tester.pumpAndSettle();

    expect(find.text('Spinach & Egg Omelette'), findsOneWidget);
    expect(find.text('Creamy Spinach Pasta'), findsNothing);
  });

  testWidgets('long press previews the steps and closes on release', (
    tester,
  ) async {
    await _openRecipes(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Spinach & Egg Omelette')),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Quick cooking process'), findsOneWidget);
    expect(find.text('1. Beat the eggs'), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(find.text('Quick cooking process'), findsNothing);
    // Releasing a long press does not open the details.
    await tester.pumpAndSettle();
    expect(find.text('WHY THIS RECIPE?'), findsNothing);
  });

  testWidgets('details list missing items and add them once', (tester) async {
    await _openRecipes(tester);
    final view = find.widgetWithText(MiseButton, 'View recipe');
    await tester.tap(view.at(1)); // Creamy Spinach Pasta
    await tester.pumpAndSettle();

    expect(find.text('WHY THIS RECIPE?'), findsOneWidget);
    expect(find.text('Missing'), findsNWidgets(2));
    expect(find.textContaining('Missing: pasta and garlic.'), findsOneWidget);

    final add = find.widgetWithText(
      MiseButton,
      'Add missing ingredients to List',
    );
    await tester.ensureVisible(add);
    await tester.tap(add);
    await settleNetwork(tester);
    expect(find.text('2 items added to your shopping list.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(add);
    await settleNetwork(tester);
    expect(
      find.text('These ingredients are already on your shopping list.'),
      findsOneWidget,
    );
  });

  testWidgets('a pantry change updates the suggestions', (tester) async {
    final t = await _openRecipes(tester);
    expect(find.text('Uses 3 pantry items'), findsOneWidget);

    // Spinach is used by the omelette: delete it from the pantry.
    t.deps.router.go(AppRoutes.pantry);
    await settleNetwork(tester);
    await tester.tap(find.text('Spinach'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete from pantry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MiseButton, 'Delete'));
    await settleNetwork(tester);

    t.deps.router.go(AppRoutes.recipes);
    await settleNetwork(tester);
    expect(find.text('Uses 3 pantry items'), findsNothing);
  });
}
