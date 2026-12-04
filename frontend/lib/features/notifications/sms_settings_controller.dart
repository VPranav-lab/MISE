import 'package:material_ui/material_ui.dart';

import 'data/sms_settings_repository.dart';
import 'models/sms_settings.dart';

/// State of Home's NOTIFICATION SETTINGS card for the signed-in user.
///
/// Rules (handover p. 14): one saved number per user; saving again
/// replaces it; alerts can only be turned on once a number is saved;
/// turning them off keeps the number.
class SmsSettingsController extends ChangeNotifier {
  SmsSettingsController({required this._repository, required this._userId});

  final SmsSettingsRepository _repository;
  final String _userId;

  SmsSettings _settings = const SmsSettings();
  bool _loading = false;
  bool _busy = false;
  String? _loadError;
  bool _disposed = false;

  SmsSettings get settings => _settings;
  bool get loading => _loading;

  /// A save is running: the card disables its controls.
  bool get busy => _busy;
  String? get loadError => _loadError;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Ignore a late notification if Home closed meanwhile (logout).
  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  Future<void> load() async {
    _loading = true;
    _loadError = null;
    notifyListeners();
    try {
      _settings = await _repository.load(_userId);
    } on Object {
      _loadError = 'Could not load your SMS settings.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Saves [input] as the number, replacing the previous one. Throws
  /// [FormatException] if it is not a valid mobile number (the card
  /// disables the button before that can happen).
  Future<void> saveNumber(String input) async {
    final number = PhoneNumbers.normalize(input);
    if (number == null) {
      throw const FormatException(PhoneNumbers.invalidMessage);
    }
    await _save(_settings.copyWith(phoneNumber: number));
  }

  /// Alerts need a number: turning them on without one is refused.
  Future<void> setEnabled(bool enabled) async {
    if (enabled && !_settings.hasNumber) {
      throw StateError('Save a mobile number first.');
    }
    await _save(_settings.copyWith(enabled: enabled));
  }

  /// Saves first, then shows: the screen never displays a state that was
  /// not stored.
  Future<void> _save(SmsSettings next) async {
    _busy = true;
    notifyListeners();
    try {
      await _repository.save(_userId, next);
      _settings = next;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
