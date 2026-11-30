import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mise/core/session/token_storage.dart';

void main() {
  // Replaces the platform channel with an in-memory map for tests.
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('writes and reads the token pair together', () async {
    final storage = SecureTokenStorage();
    expect(await storage.read(), isNull);

    await storage.write(
      const TokenPair(accessToken: 'jwt', refreshToken: 'abc123'),
    );
    final tokens = await storage.read();
    expect(tokens?.accessToken, 'jwt');
    expect(tokens?.refreshToken, 'abc123');

    await storage.clear();
    expect(await storage.read(), isNull);
  });

  test('a corrupted value is treated as no session and removed', () async {
    FlutterSecureStorage.setMockInitialValues({
      'mise.session.tokens': 'not json',
    });
    final storage = SecureTokenStorage();
    expect(await storage.read(), isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });
}
