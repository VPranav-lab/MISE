import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/sms_settings.dart';

/// SMS settings of a user. Per user, not per workspace: joining or leaving
/// a household keeps the same number.
///
/// Today stored on the device ([LocalSmsSettingsRepository]); an API
/// implementation will replace it when the backend exposes the endpoint.
abstract interface class SmsSettingsRepository {
  Future<SmsSettings> load(String userId);

  Future<void> save(String userId, SmsSettings settings);
}

class LocalSmsSettingsRepository implements SmsSettingsRepository {
  // Callers write `prefs:`; the field stays private.
  LocalSmsSettingsRepository({required this._prefs});

  final SharedPreferencesAsync _prefs;

  String _key(String userId) => 'sms_settings.$userId';

  @override
  Future<SmsSettings> load(String userId) async {
    final raw = await _prefs.getString(_key(userId));
    if (raw == null) return const SmsSettings();
    return SmsSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> save(String userId, SmsSettings settings) =>
      _prefs.setString(_key(userId), jsonEncode(settings.toJson()));
}
