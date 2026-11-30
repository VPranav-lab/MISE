import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../../helpers/fake_backend.dart';
import '../../../helpers/test_app.dart';

Future<TestDeps> _openSignUp(WidgetTester tester) async {
  final t = createTestDependencies();
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  await tester.runAsync(t.deps.session.restore);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(MiseButton, 'Create account'));
  await tester.pumpAndSettle();
  return t;
}

Future<void> _fill(
  WidgetTester tester, {
  String password = 'MisePassword123!',
}) async {
  final values = [
    'Alex',
    'Morgan',
    'alex_morgan',
    'alex@example.com',
    password,
    password,
  ];
  for (var i = 0; i < values.length; i++) {
    await tester.enterText(find.byType(TextField).at(i), values[i]);
  }
}

Future<void> _submit(WidgetTester tester) async {
  final button = find.widgetWithText(MiseButton, 'Create account');
  await tester.ensureVisible(button);
  await tester.tap(button);
}

void main() {
  testWidgets('a short password is rejected locally', (tester) async {
    final t = await _openSignUp(tester);
    final before = t.backend.requests.length;

    await _fill(tester, password: 'short');
    await _submit(tester);
    await tester.pumpAndSettle();

    expect(find.text('Use at least 12 characters'), findsOneWidget);
    expect(t.backend.requests.length, before);
  });

  testWidgets('a taken username is shown under the username field', (
    tester,
  ) async {
    final t = await _openSignUp(tester);
    t.backend.handler = (_) =>
        (409, FakeBackend.fail('USERNAME_ALREADY_EXISTS'));

    await _fill(tester);
    await _submit(tester);
    await settleNetwork(tester);

    expect(find.text('This username is already taken.'), findsOneWidget);
    final body = t.backend.requests.last.body! as Map;
    expect(body['email'], 'alex@example.com');
  });
}
