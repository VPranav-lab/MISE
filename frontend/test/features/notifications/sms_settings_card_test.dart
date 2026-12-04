import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/theme/mise_theme.dart';
import 'package:mise/features/notifications/data/sms_settings_repository.dart';
import 'package:mise/features/notifications/sms_settings_controller.dart';
import 'package:mise/features/notifications/widgets/sms_settings_card.dart';
import 'package:mise/widgets/atoms/mise_button.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

Future<SmsSettingsController> _pumpCard(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(1206, 2622)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  final sms = SmsSettingsController(
    repository: LocalSmsSettingsRepository(prefs: SharedPreferencesAsync()),
    userId: '1',
  );
  await tester.runAsync(sms.load);
  await tester.pumpWidget(
    MaterialApp(
      theme: MiseTheme.light(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: ChangeNotifierProvider.value(
            value: sms,
            child: const SmsSettingsCard(),
          ),
        ),
      ),
    ),
  );
  return sms;
}

MiseButton _button(WidgetTester tester, String label) =>
    tester.widget<MiseButton>(find.widgetWithText(MiseButton, label));

Switch _switch(WidgetTester tester) =>
    tester.widget<Switch>(find.byType(Switch));

Future<void> _tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Add Number stays disabled while empty or invalid', (
    tester,
  ) async {
    await _pumpCard(tester);

    expect(_button(tester, 'Add Number').onPressed, isNull);
    expect(_switch(tester).onChanged, isNull, reason: 'no number yet');
    expect(find.text('Add a mobile number to turn on SMS alerts.'), findsOne);

    await tester.enterText(find.byType(TextField), '691');
    await tester.pump();
    expect(_button(tester, 'Add Number').onPressed, isNull);
    expect(find.textContaining('Enter a valid mobile number'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '+30 691 234 5678');
    await tester.pump();
    expect(_button(tester, 'Add Number').onPressed, isNotNull);
    expect(find.textContaining('Enter a valid mobile number'), findsNothing);
  });

  testWidgets('after saving: saved number, Update Number, switch usable', (
    tester,
  ) async {
    final sms = await _pumpCard(tester);

    await tester.enterText(find.byType(TextField), '+30 691 234 5678');
    await tester.pump();
    await _tapAndSettle(tester, find.widgetWithText(MiseButton, 'Add Number'));

    expect(sms.settings.phoneNumber, '+306912345678');
    expect(find.text('+306912345678'), findsOneWidget);
    expect(find.text('Mobile number saved.'), findsOneWidget);
    expect(find.widgetWithText(MiseButton, 'Update Number'), findsOneWidget);
    expect(_switch(tester).onChanged, isNotNull);

    await _tapAndSettle(tester, find.byType(Switch));
    expect(sms.settings.enabled, isTrue);

    // Update replaces the previous number.
    await tester.enterText(find.byType(TextField), '6999999999');
    await tester.pump();
    await _tapAndSettle(
      tester,
      find.widgetWithText(MiseButton, 'Update Number'),
    );
    expect(find.text('6999999999'), findsOneWidget);
    expect(find.text('+306912345678'), findsNothing);

    // Off keeps the number.
    await _tapAndSettle(tester, find.byType(Switch));
    expect(sms.settings.enabled, isFalse);
    expect(sms.settings.phoneNumber, '6999999999');
    expect(find.text('6999999999'), findsOneWidget);
  });
}
