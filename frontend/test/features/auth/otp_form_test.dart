import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/core/api/api_exception.dart';
import 'package:mise/features/auth/data/auth_repository.dart';
import 'package:mise/features/auth/widgets/otp_form.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/host.dart';

const _timing = OtpTiming(
  expiresIn: Duration(minutes: 10),
  resendAfter: Duration(seconds: 60),
);

void main() {
  testWidgets('keeps only digits, max six, and sends the code as text', (
    tester,
  ) async {
    String? sent;
    await tester.pumpWidget(
      host(
        SingleChildScrollView(
          child: OtpForm(
            verifyLabel: 'Verify email',
            onVerify: (code) async => sent = code,
            onResend: () async => _timing,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '04a8291999');
    await tester.tap(find.widgetWithText(MiseButton, 'Verify email'));
    await tester.pump();

    expect(sent, '048291');
  });

  testWidgets('shows the server error for a wrong code', (tester) async {
    await tester.pumpWidget(
      host(
        SingleChildScrollView(
          child: OtpForm(
            verifyLabel: 'Verify',
            onVerify: (_) async => throw const ApiException(
              code: 'INVALID_OTP',
              message: 'Invalid',
            ),
            onResend: () async => _timing,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.widgetWithText(MiseButton, 'Verify'));
    await tester.pump();

    expect(find.text('This code is not correct.'), findsOneWidget);
  });

  testWidgets('resend is locked during the cooldown, then counts again', (
    tester,
  ) async {
    var resends = 0;
    await tester.pumpWidget(
      host(
        SingleChildScrollView(
          child: OtpForm(
            verifyLabel: 'Verify',
            initialCooldown: const Duration(seconds: 3),
            onVerify: (_) async {},
            onResend: () async {
              resends++;
              return _timing;
            },
          ),
        ),
      ),
    );

    expect(find.text('Resend code in 0:03'), findsOneWidget);
    await tester.tap(find.text('Resend code in 0:03'));
    expect(resends, 0);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Resend code'), findsOneWidget);

    await tester.tap(find.text('Resend code'));
    await tester.pump();
    expect(resends, 1);
    expect(find.text('Resend code in 1:00'), findsOneWidget);
    expect(find.textContaining('new code is on its way'), findsOneWidget);
  });
}
