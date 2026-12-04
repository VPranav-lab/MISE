import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/notifications/data/sms_settings_repository.dart';
import 'package:mise/features/notifications/models/sms_settings.dart';
import 'package:mise/features/notifications/sms_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  late LocalSmsSettingsRepository repository;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    repository = LocalSmsSettingsRepository(prefs: SharedPreferencesAsync());
  });

  group('PhoneNumbers.normalize', () {
    test('keeps digits and a leading +', () {
      expect(PhoneNumbers.normalize(' +30 691 234-5678 '), '+306912345678');
      expect(PhoneNumbers.normalize('(691) 234.5678'), '6912345678');
    });

    test('rejects what is not a mobile number', () {
      expect(PhoneNumbers.normalize(''), isNull);
      expect(PhoneNumbers.normalize('1234567'), isNull, reason: 'too short');
      expect(PhoneNumbers.normalize('1234567890123456'), isNull);
      expect(PhoneNumbers.normalize('69123abc45'), isNull);
      expect(PhoneNumbers.normalize('30+6912345678'), isNull);
    });
  });

  test('a new user has no number and alerts off', () async {
    final sms = SmsSettingsController(repository: repository, userId: '1');
    await sms.load();

    expect(sms.settings.hasNumber, isFalse);
    expect(sms.settings.enabled, isFalse);
  });

  test('alerts cannot be turned on without a number', () async {
    final sms = SmsSettingsController(repository: repository, userId: '1');
    await sms.load();

    expect(() => sms.setEnabled(true), throwsStateError);
    expect(sms.settings.enabled, isFalse);
  });

  test('saving again replaces the number; off keeps it', () async {
    final sms = SmsSettingsController(repository: repository, userId: '1');
    await sms.load();

    await sms.saveNumber('+30 691 111 1111');
    await sms.setEnabled(true);
    await sms.saveNumber('6922222222');
    await sms.setEnabled(false);

    expect(sms.settings.phoneNumber, '6922222222');
    expect(sms.settings.enabled, isFalse);

    // Stored, per user.
    final reloaded = SmsSettingsController(repository: repository, userId: '1');
    await reloaded.load();
    expect(reloaded.settings.phoneNumber, '6922222222');
    final other = SmsSettingsController(repository: repository, userId: '2');
    await other.load();
    expect(other.settings.hasNumber, isFalse);
  });

  test('an invalid number is refused and nothing changes', () async {
    final sms = SmsSettingsController(repository: repository, userId: '1');
    await sms.load();
    await sms.saveNumber('6911111111');

    expect(() => sms.saveNumber('12'), throwsFormatException);
    expect(sms.settings.phoneNumber, '6911111111');
  });
}
