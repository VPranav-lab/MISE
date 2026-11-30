import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/test_app.dart';

Future<void> _openAddFood(WidgetTester tester) async {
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
  await tester.tap(find.widgetWithText(MiseButton, 'Add To Pantry'));
  await tester.pumpAndSettle();
}

Finder _field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(Column)).first;

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.enterText(
    find.descendant(of: _field(label), matching: find.byType(TextField)),
    text,
  );
}

Future<void> _save(WidgetTester tester) async {
  final button = find.widgetWithText(MiseButton, 'Add to Pantry');
  await tester.ensureVisible(button);
  await tester.tap(button);
  await settleNetwork(tester);
}

void main() {
  testWidgets('name and positive quantity are required', (tester) async {
    await _openAddFood(tester);
    await _type(tester, 'Quantity *', '0');
    await _save(tester);

    expect(find.text('Food name is required'), findsOneWidget);
    expect(find.text('Quantity must be more than 0'), findsOneWidget);
    expect(find.text('Add Food'), findsOneWidget);
  });

  testWidgets('a new item appears in the Pantry with a confirmation', (
    tester,
  ) async {
    await _openAddFood(tester);
    await _type(tester, 'Food name *', 'Bread');
    await _type(tester, 'Quantity *', '0,5');
    await tester.tap(find.text('Kg'));
    await tester.tap(find.text('Cupboard'));
    await _type(tester, 'Minimum stock (optional)', '1');
    await _save(tester);

    expect(find.text('My Pantry'), findsOneWidget);
    expect(find.text('Bread added to Pantry!'), findsOneWidget);
    // 0.5 Kg is below the minimum of 1 Kg.
    await tester.enterText(find.byType(TextField), 'bread');
    await tester.pump();
    expect(find.text('Cupboard · Min 1 Kg'), findsOneWidget);
    expect(find.text('Low Stock'), findsOneWidget);
  });

  testWidgets('the same product without an expiry date is a separate lot', (
    tester,
  ) async {
    await _openAddFood(tester);
    await _type(tester, 'Food name *', 'tomatoes');
    await _type(tester, 'Quantity *', '2');
    await tester.tap(find.text('Cupboard'));
    await _save(tester);

    // Demo tomatoes have an expiry date, this one does not: separate lot.
    expect(find.text('tomatoes added to Pantry!'), findsOneWidget);
  });

  testWidgets('a typed barcode prefills the form but never the expiry', (
    tester,
  ) async {
    await _openAddFood(tester);
    await tester.tap(find.text('Scan product barcode'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Type the code instead'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      '3428270003131',
    );
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();

    expect(find.text('Product found!'), findsOneWidget);
    await tester.tap(find.text('Use this product'));
    await tester.pumpAndSettle();

    expect(find.text('Whole milk'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('DD/MM/YYYY'), findsOneWidget);
  });
}
