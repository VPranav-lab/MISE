import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../../helpers/auth_fixtures.dart';
import '../../../helpers/fake_backend.dart';
import '../../../helpers/test_app.dart';

/// Starts the app signed out and opens the Login screen from Welcome.
Future<TestDeps> _openLogin(WidgetTester tester) async {
  final t = createTestDependencies();
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  await tester.runAsync(t.deps.session.restore);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
  return t;
}

final _loginButton = find.widgetWithText(MiseButton, 'Log in');
Finder _field(int index) => find.byType(TextField).at(index);

void main() {
  testWidgets('empty fields are rejected before calling the server', (
    tester,
  ) async {
    final t = await _openLogin(tester);
    final before = t.backend.requests.length;

    await tester.tap(_loginButton);
    await tester.pump();

    expect(find.text('Enter your username or email'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
    expect(t.backend.requests.length, before);
  });

  testWidgets('valid credentials open the app', (tester) async {
    final t = await _openLogin(tester);
    t.backend.handler = (_) => (200, FakeBackend.ok(sessionData()));

    await tester.enterText(_field(0), 'alex_morgan');
    await tester.enterText(_field(1), 'MisePassword123!');
    await tester.tap(_loginButton);
    await settleNetwork(tester);

    expect(find.text('Hello Alex'), findsOneWidget);
    expect((await t.tokens.read())?.accessToken, 'jwt-1');
  });

  testWidgets('wrong credentials show a generic error', (tester) async {
    final t = await _openLogin(tester);
    t.backend.handler = (_) => (401, FakeBackend.fail('INVALID_CREDENTIALS'));

    await tester.enterText(_field(0), 'alex');
    await tester.enterText(_field(1), 'wrong');
    await tester.tap(_loginButton);
    await settleNetwork(tester);

    expect(find.text('Incorrect username, email or password.'), findsOneWidget);
    expect(find.text('Hello Alex'), findsNothing);
  });
}
