import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Access + refresh token pair returned by login, verify-email and refresh.
class TokenPair {
  const TokenPair({required this.accessToken, required this.refreshToken});

  final String accessToken;

  /// 64 hex characters, rotated on every refresh.
  final String refreshToken;
}

/// Where the session tokens are kept between app launches.
///
/// The two tokens are always written together, as one value, so the app
/// never ends up with a new access token and an old refresh token
/// (API doc §8.1). Passwords and OTP codes are never stored.
abstract interface class TokenStorage {
  Future<TokenPair?> read();
  Future<void> write(TokenPair tokens);
  Future<void> clear();
}

/// Production storage: Android Keystore-backed encrypted storage.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'mise.session.tokens';
  final FlutterSecureStorage _storage;

  @override
  Future<TokenPair?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return TokenPair(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
      );
    } on Object {
      // Corrupted value: behave as if there were no session.
      await clear();
      return null;
    }
  }

  @override
  Future<void> write(TokenPair tokens) => _storage.write(
    key: _key,
    value: jsonEncode({
      'accessToken': tokens.accessToken,
      'refreshToken': tokens.refreshToken,
    }),
  );

  @override
  Future<void> clear() => _storage.delete(key: _key);
}

/// Keeps tokens in memory only. Used by tests.
class InMemoryTokenStorage implements TokenStorage {
  TokenPair? _tokens;

  @override
  Future<TokenPair?> read() async => _tokens;

  @override
  Future<void> write(TokenPair tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}
