import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../../helpers/fake_backend.dart';
import '../../../helpers/test_app.dart';

void main() {
  testWidgets('forgot password → code → new password → login', (tester) async {
    final t = createTestDependencies();
    await tester.pumpWidget(MiseApp(dependencies: t.deps));
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();

    final token = 'a' * 64;
    t.backend.handler = (req) => switch (req.path) {
      '/api/auth/forgot-password' => (
        200,
        FakeBackend.ok({'expiresInSeconds': 600, 'resendAfterSeconds': 60}),
      ),
      '/api/auth/verify-reset-otp' => (
        200,
        FakeBackend.ok({'resetToken': token, 'expiresInSeconds': 600}),
      ),
      '/api/auth/reset-password' => (
        200,
        FakeBackend.ok({'passwordReset': true}),
      ),
      _ => (404, FakeBackend.fail('ROUTE_NOT_FOUND')),
    };

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Alex@Example.com');
    await tester.tap(find.widgetWithText(MiseButton, 'Send reset code'));
    await settleNetwork(tester);

    expect(find.text('Enter reset code'), findsOneWidget);
    expect(
      find.textContaining('If an account exists for alex@example.com'),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.widgetWithText(MiseButton, 'Continue'));
    await settleNetwork(tester);

    expect(find.text('Choose a new password'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'NewMisePassword456!');
    await tester.enterText(find.byType(TextField).at(1), 'NewMisePassword456!');
    await tester.tap(find.widgetWithText(MiseButton, 'Save new password'));
    await settleNetwork(tester);

    expect(
      find.text('Password changed. Log in with your new password.'),
      findsOneWidget,
    );
    final reset = t.backend.requests.last;
    expect((reset.body! as Map)['resetToken'], token);
  });

  testWidgets('an expired reset token offers to start again', (tester) async {
    final t = createTestDependencies();
    await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
    await tester.pumpWidget(MiseApp(dependencies: t.deps));
    await tester.runAsync(t.deps.session.restore);
    await tester.pumpAndSettle();
    t.backend.handler = (req) => switch (req.path) {
      '/api/auth/verify-reset-otp' => (
        200,
        FakeBackend.ok({'resetToken': 'b' * 64}),
      ),
      '/api/auth/reset-password' => (
        400,
        FakeBackend.fail('RESET_TOKEN_EXPIRED'),
      ),
      _ => (200, FakeBackend.ok({'resendAfterSeconds': 60})),
    };

    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'alex@example.com');
    await tester.tap(find.widgetWithText(MiseButton, 'Send reset code'));
    await settleNetwork(tester);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.widgetWithText(MiseButton, 'Continue'));
    await settleNetwork(tester);
    await tester.enterText(find.byType(TextField).at(0), 'NewMisePassword456!');
    await tester.enterText(find.byType(TextField).at(1), 'NewMisePassword456!');
    await tester.tap(find.widgetWithText(MiseButton, 'Save new password'));
    await settleNetwork(tester);

    expect(
      find.text('This reset link has expired. Please start again.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(MiseButton, 'Start again'));
    await tester.pumpAndSettle();
    expect(find.text('Forgot password'), findsOneWidget);
  });
}
