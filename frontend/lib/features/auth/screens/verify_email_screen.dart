import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../data/auth_repository.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/otp_form.dart';

/// AUTH-03 Verify email: 6-digit code sent to [email].
///
/// Reached after Sign Up, or from Login when the account is not verified
/// yet ([resendOnOpen] then asks for a fresh code). Success opens a session
/// and the router continues to onboarding.
class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({
    super.key,
    required this.email,
    this.resendOnOpen = false,
  });

  final String email;
  final bool resendOnOpen;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthRepository>();
    return AuthScaffold(
      title: 'Verify your email',
      backLabel: 'Back',
      onBack: () => context.go(AppRoutes.welcome),
      children: [
        Text.rich(
          TextSpan(
            text: 'We sent a 6-digit code to ',
            children: [
              TextSpan(
                text: email,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const TextSpan(text: '. It is valid for 10 minutes.'),
            ],
          ),
          style: MiseText.bodySmall,
        ),
        const SizedBox(height: MiseSpacing.xl),
        OtpForm(
          verifyLabel: 'Verify email',
          // Registration has just sent a code: wait before allowing resend.
          initialCooldown: resendOnOpen
              ? Duration.zero
              : const Duration(seconds: 60),
          resendOnOpen: resendOnOpen,
          onVerify: (code) async {
            final account = await auth.verifyEmail(email: email, code: code);
            if (!context.mounted) return;
            context.read<SessionController>().signedIn(
              account,
              fromEmailVerification: true,
            );
          },
          onResend: () => auth.resendVerificationCode(email),
          onError: (e) {
            if (e.code != 'EMAIL_ALREADY_VERIFIED') return false;
            context.go(AppRoutes.login);
            return true;
          },
        ),
        const SizedBox(height: MiseSpacing.sm),
        Center(
          child: MiseTextLink(
            label: 'Change email address',
            onTap: () => context.go(AppRoutes.signUp),
          ),
        ),
      ],
    );
  }
}
