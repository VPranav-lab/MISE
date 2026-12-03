import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/router/app_routes.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/fake_voice.dart';
import '../../helpers/test_app.dart';

Future<void> _openCooking(WidgetTester tester, FakeVoiceService voice) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final t = createTestDependencies(voice: voice);
  await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
  t.backend.handler = (_) => (
    200,
    FakeBackend.ok({'user': userJson(), 'workspace': personalWorkspaceJson()}),
  );
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  await tester.runAsync(t.deps.session.restore);
  await settleNetwork(tester);
  t.deps.router.go(AppRoutes.recipeDetails('spinach-egg-omelette'));
  await settleNetwork(tester);
  final start = find.widgetWithText(MiseButton, 'Start Cooking');
  await tester.ensureVisible(start);
  await tester.tap(start);
  await tester.pumpAndSettle();
}

MiseButton _button(WidgetTester tester, String label) =>
    tester.widget<MiseButton>(find.widgetWithText(MiseButton, label));

Future<void> _tap(WidgetTester tester, String label) async {
  final f = find.widgetWithText(MiseButton, label);
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('manual steps 1 to 5, Finish only on the last', (tester) async {
    await _openCooking(tester, FakeVoiceService());

    expect(find.text('Cooking Mode'), findsOneWidget);
    expect(find.text('STEP 1 OF 5'), findsOneWidget);
    expect(find.text('Beat the eggs'), findsOneWidget);
    expect(_button(tester, '‹ Back').onPressed, isNull);
    expect(_button(tester, 'Finish Cooking').onPressed, isNull);

    for (var i = 0; i < 4; i++) {
      await _tap(tester, 'Next ›');
    }
    expect(find.text('STEP 5 OF 5'), findsOneWidget);
    expect(find.text('Serve the omelette'), findsOneWidget);
    expect(_button(tester, 'Next ›').onPressed, isNull);

    await _tap(tester, 'Finish Cooking');
    expect(find.text('Enjoy your meal!'), findsOneWidget);
    expect(find.text('WHY THIS RECIPE?'), findsOneWidget);
  });

  testWidgets('voice mode keeps the step and follows spoken commands', (
    tester,
  ) async {
    final voice = FakeVoiceService();
    await _openCooking(tester, voice);
    await _tap(tester, 'Next ›');

    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    expect(find.text('STEP 2 OF 5'), findsOneWidget);
    expect(find.text('Say "next step", "repeat" or "back"'), findsOneWidget);
    expect(voice.spoken.last, startsWith('Step 2.'));

    voice.hear('next step');
    await tester.pumpAndSettle();
    expect(find.text('STEP 3 OF 5'), findsOneWidget);
    expect(find.text('Last heard: "next step"'), findsOneWidget);
  });

  testWidgets('a refused microphone keeps manual mode and explains why', (
    tester,
  ) async {
    await _openCooking(tester, FakeVoiceService(available: false));
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Allow the microphone'), findsOneWidget);
    expect(_button(tester, 'Next ›').onPressed, isNotNull);
  });
}
