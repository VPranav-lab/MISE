import 'package:dio/dio.dart';
import 'package:mise/app_dependencies.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/token_storage.dart';

import 'fake_backend.dart';

/// App services wired to a [FakeBackend], for whole-app widget tests.
({AppDependencies deps, FakeBackend backend, InMemoryTokenStorage tokens})
createTestDependencies() {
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
