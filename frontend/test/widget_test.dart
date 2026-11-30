import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/app_dependencies.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/session_controller.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:mise/main.dart';
import 'package:provider/provider.dart';

import 'helpers/fake_backend.dart';

void main() {
  testWidgets('MiseApp provides the shared services to its screens', (
    tester,
  ) async {
    final tokens = InMemoryTokenStorage();
    final deps = AppDependencies(
      tokens: tokens,
      api: ApiClient(
        baseUrl: 'http://test',
        tokens: tokens,
        dio: Dio()
          ..httpClientAdapter = FakeBackend((_) => (200, FakeBackend.ok({}))),
      ),
    );

    await tester.pumpWidget(MiseApp(dependencies: deps));

    expect(find.text('Design tokens'), findsOneWidget);
    final context = tester.element(find.text('Design tokens'));
    expect(context.read<ApiClient>(), same(deps.api));
    expect(context.read<SessionController>().status, SessionStatus.unknown);
  });
}
