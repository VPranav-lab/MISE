import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/app_dependencies.dart';
import 'package:mise/core/api/api_client.dart';
import 'package:mise/core/session/token_storage.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'fake_backend.dart';
import 'fake_voice.dart';

typedef TestDeps = ({
  AppDependencies deps,
  FakeBackend backend,
  InMemoryTokenStorage tokens,
});

/// App services wired to a [FakeBackend], for whole-app widget tests.
TestDeps createTestDependencies({FakeVoiceService? voice}) {
  // Local pantry storage starts empty in every test.
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  final tokens = InMemoryTokenStorage();
  final backend = FakeBackend(
    (_) => (401, FakeBackend.fail('AUTHENTICATION_REQUIRED')),
  );
  final deps = AppDependencies(
    voiceFactory: voice == null ? FakeVoiceService.new : () => voice,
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
