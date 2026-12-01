import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:mise/widgets/organisms/mise_bottom_bar.dart';

import '../../helpers/auth_fixtures.dart';
import '../../helpers/fake_backend.dart';
import '../../helpers/test_app.dart';

/// Starts the app with a signed-in personal user, on the Pantry tab.
Future<void> _signedIn(WidgetTester tester) async {
  final t = createTestDependencies();
  await t.tokens.write(const TokenPair(accessToken: 'a', refreshToken: 'r'));
  t.backend.handler = (_) => (
    200,
    FakeBackend.ok({'user': userJson(), 'workspace': personalWorkspaceJson()}),
  );
  await tester.pumpWidget(MiseApp(dependencies: t.deps));
  // Real network futures (Dio) need real time, not the test's fake clock.
  await tester.runAsync(t.deps.session.restore);
  await settleNetwork(tester);
}

void main() {
  group('Main shell', () {
    testWidgets('the app opens on Pantry with the bottom bar', (tester) async {
      await _signedIn(tester);
      expect(find.text('My Pantry'), findsOneWidget);
      expect(find.byType(MiseBottomBar), findsOneWidget);
    });

    testWidgets('the bar switches between the four root tabs', (tester) async {
      await _signedIn(tester);

      await tester.tap(find.text('List'));
      await settleNetwork(tester);
      expect(find.text('Shopping List'), findsOneWidget);

      await tester.tap(find.text('Home'));
      await settleNetwork(tester);
      expect(find.text('Home'), findsNWidgets(2)); // title + tab label

      await tester.tap(find.text('Recipes'));
      await settleNetwork(tester);
      expect(find.text('Suggested recipes'.toUpperCase()), findsOneWidget);

      await tester.tap(find.text('Pantry'));
      await settleNetwork(tester);
      expect(find.text('My Pantry'), findsOneWidget);
    });

    testWidgets('secondary pages open without the bottom bar', (tester) async {
      await _signedIn(tester);

      await tester.tap(find.text('Add To Pantry'));
      await settleNetwork(tester);
      expect(find.text('Back to Pantry list'), findsOneWidget);
      expect(find.byType(MiseBottomBar), findsNothing);

      await tester.tap(find.text('Back to Pantry list'));
      await settleNetwork(tester);
      expect(find.text('My Pantry'), findsOneWidget);
      expect(find.byType(MiseBottomBar), findsOneWidget);
    });
  });
}
