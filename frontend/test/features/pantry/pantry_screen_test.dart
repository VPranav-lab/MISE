import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/test_app.dart';

/// Starts the app signed in; the demo pantry is seeded on first load.
Future<TestDeps> _openPantry(WidgetTester tester) async {
  // Phone-sized screen (411 × 914 dp) so every demo item is built.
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
  return t;
}

void main() {
  testWidgets('shows the demo items with their statuses', (tester) async {
    await _openPantry(tester);

    expect(find.text('My Pantry'), findsOneWidget);
    expect(find.text('Eggs'), findsOneWidget);
    expect(find.text('Low Stock'), findsOneWidget);
    expect(find.text('Expiring soon'), findsWidgets);
    expect(find.text('Fridge · Min 3'), findsOneWidget);
  });

  testWidgets('search filters by name', (tester) async {
    await _openPantry(tester);
    await tester.enterText(find.byType(TextField), 'ric');
    await tester.pump();
    expect(find.text('Rice'), findsOneWidget);
    expect(find.text('Eggs'), findsNothing);
  });

  testWidgets('low stock filter from the dialog', (tester) async {
    await _openPantry(tester);
    await tester.tap(find.byTooltip('Filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low stock').last);
    await tester.pumpAndSettle();

    expect(find.text('Eggs'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    expect(find.text('LOW STOCK'), findsOneWidget);
  });

  testWidgets('the stepper changes the quantity and clears low stock', (
    tester,
  ) async {
    await _openPantry(tester);
    await tester.tap(find.byTooltip('Increase Eggs'));
    await settleNetwork(tester);

    expect(find.text('Low Stock'), findsNothing);
  });

  testWidgets('swipe right asks before deleting', (tester) async {
    await _openPantry(tester);

    await tester.drag(find.text('Rice'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(
      find.text('Are you sure you want to delete Rice from your pantry?'),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Rice'), findsOneWidget);

    await tester.drag(find.text('Rice'), const Offset(500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MiseButton, 'Delete'));
    await settleNetwork(tester);
    expect(find.text('Rice'), findsNothing);
    expect(find.text('Rice deleted from Pantry'), findsOneWidget);
  });

  testWidgets('tapping a card offers delete without the gesture', (
    tester,
  ) async {
    await _openPantry(tester);
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete from pantry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MiseButton, 'Delete'));
    await settleNetwork(tester);

    expect(find.text('Milk'), findsNothing);
  });
}
