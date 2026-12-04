import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/features/shopping/widgets/shopping_item_card.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import 'auth_fixtures.dart';
import 'fake_backend.dart';
import 'test_app.dart';

/// Signs in (personal unless [setUp] creates a household) and opens the
/// List tab of the whole app.
Future<TestDeps> openListTab(
  WidgetTester tester, {
  Future<void> Function(TestDeps t)? setUp,
}) => openAppTab(tester, 'List', setUp: setUp);

/// Signs in (personal unless [setUp] creates a household) and opens the
/// [tab] of the bottom bar ("Pantry", "Recipes", "List", "Home").
Future<TestDeps> openAppTab(
  WidgetTester tester,
  String tab, {
  Future<void> Function(TestDeps t)? setUp,
}) async {
  // Phone-sized screen (the D2 frames are 402 x 874): the list is lazy and
  // only builds what fits on screen.
  tester.view
    ..physicalSize = const Size(1206, 2622)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final t = createTestDependencies();
  if (setUp != null) await tester.runAsync(() => setUp(t));
  await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
  t.backend.handler = (_) => (
    200,
    FakeBackend.ok({'user': userJson(), 'workspace': personalWorkspaceJson()}),
  );
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  await tester.runAsync(t.deps.session.restore);
  await settleNetwork(tester);
  await tester.tap(find.text(tab).last);
  await settleNetwork(tester);
  return t;
}

/// The shopping card of [name].
Finder shoppingCard(String name) =>
    find.ancestor(of: find.text(name), matching: find.byType(ShoppingItemCard));

/// The [label] button on [item]'s card.
Finder cardButton(String item, String label) => find.descendant(
  of: shoppingCard(item),
  matching: find.widgetWithText(MiseButton, label),
);

/// Scrolls to [finder], taps it and waits for storage and animations.
Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await settleNetwork(tester);
}
