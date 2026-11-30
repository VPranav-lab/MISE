import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/app_dependencies.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/token_storage.dart';

import 'fake_backend.dart';

typedef TestDeps = ({
  AppDependencies deps,
  FakeBackend backend,
  InMemoryTokenStorage tokens,
});

/// App services wired to a [FakeBackend], for whole-app widget tests.
TestDeps createTestDependencies() {
  final tokens = InMemoryTokenStorage();
  final backend = FakeBackend(
    (_) => (401, FakeBackend.fail('AUTHENTICATION_REQUIRED')),
  );
  final deps = AppDependencies(
    tokens: tokens,
    api: ApiClient(
      baseUrl: 'http://test',
      tokens: tokens,
      dio: Dio()..httpClientAdapter = backend,
    ),
  );
  return (deps: deps, backend: backend, tokens: tokens);
}

/// Lets real network futures complete, then settles the UI.
Future<void> settleNetwork(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}
