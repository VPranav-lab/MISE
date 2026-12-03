import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../../helpers/auth_fixtures.dart';
import '../../../helpers/fake_backend.dart';
import '../../../helpers/test_app.dart';

void main() {
  testWidgets('sign up → verify email → onboarding', (tester) async {
    final t = createTestDependencies();
    await tester.pumpWidget(MiseApp(dependencies: t.deps));
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    t.backend.handler = (req) => switch (req.path) {
      '/api/auth/register' => (
        201,
        FakeBackend.ok({'expiresInSeconds': 600, 'resendAfterSeconds': 60}),
      ),
      '/api/auth/verify-email' => (
        200,
        FakeBackend.ok({...sessionData(), 'nextScreen': 'ONBOARDING'}),
      ),
      _ => (404, FakeBackend.fail('ROUTE_NOT_FOUND')),
    };

    await tester.tap(find.widgetWithText(MiseButton, 'Create account'));
    await tester.pumpAndSettle();
    const values = [
      'Alex',
      'Morgan',
      'alex_morgan',
      'Alex@Example.com',
      'MisePassword123!',
      'MisePassword123!',
    ];
    for (var i = 0; i < values.length; i++) {
      await tester.enterText(find.byType(TextField).at(i), values[i]);
    }
    final create = find.widgetWithText(MiseButton, 'Create account');
    await tester.ensureVisible(create);
    await tester.tap(create);
    await settleNetwork(tester);

    expect(find.text('Verify your email'), findsOneWidget);
    expect(
      find.textContaining('alex@example.com', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Resend code in 1:00'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '048291');
    await tester.tap(find.widgetWithText(MiseButton, 'Verify email'));
    await settleNetwork(tester);

    expect(find.text('How would you like to use MISE?'), findsOneWidget);
    final verify = t.backend.requests.last;
    expect(verify.body, {'email': 'alex@example.com', 'code': '048291'});
  });

  testWidgets('login with an unverified account asks for a fresh code', (
    tester,
  ) async {
    final t = createTestDependencies();
    await tester.pumpWidget(MiseApp(dependencies: t.deps));
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    t.backend.handler = (req) => switch (req.path) {
      '/api/auth/login' => (
        403,
        FakeBackend.fail(
          'EMAIL_NOT_VERIFIED',
          details: {'email': 'alex@example.com'},
        ),
      ),
      _ => (
        200,
        FakeBackend.ok({'expiresInSeconds': 600, 'resendAfterSeconds': 60}),
      ),
    };

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'alex_morgan');
    await tester.enterText(find.byType(TextField).at(1), 'MisePassword123!');
    await tester.tap(find.widgetWithText(MiseButton, 'Log in'));
    await settleNetwork(tester);
    await settleNetwork(tester);

    expect(find.text('Verify your email'), findsOneWidget);
    expect(t.backend.requests.last.path, '/api/auth/resend-otp');
    expect(find.text('Resend code in 1:00'), findsOneWidget);
  });
}
