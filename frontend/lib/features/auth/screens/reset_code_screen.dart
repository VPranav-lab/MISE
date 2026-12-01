import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../data/auth_repository.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_form.dart';

/// What the new-password screen needs. The reset token is passed in
/// memory (router `extra`), never in the URL or on disk.
class ResetPasswordArgs {
  const ResetPasswordArgs({required this.email, required this.resetToken});

  final String email;
  final String resetToken;
}

/// AUTH-06 Reset code: a separate code from email verification, with its
/// own resend (through forgot-password) and expiry.
class ResetCodeScreen extends StatelessWidget {
  const ResetCodeScreen({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthRepository>();
    return AuthScaffold(
      title: 'Enter reset code',
      backLabel: 'Back',
      children: [
        Text(
          // Generic on purpose: never confirm that the account exists.
          'If an account exists for $email, we sent it a 6-digit code. '
          'It is valid for 10 minutes.',
          style: MiseText.bodySmall,
        ),
        const SizedBox(height: MiseSpacing.xl),
        OtpForm(
          verifyLabel: 'Continue',
          initialCooldown: const Duration(seconds: 60),
          onVerify: (code) async {
            final token = await auth.verifyResetCode(email: email, code: code);
            if (!context.mounted) return;
            context.pushReplacement(
              AppRoutes.resetPassword,
              extra: ResetPasswordArgs(email: email, resetToken: token),
            );
          },
          onResend: () => auth.forgotPassword(email),
        ),
      ],
    );
  }
}
