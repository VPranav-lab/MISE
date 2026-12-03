import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/success_banner.dart';
import '../auth_error_messages.dart';
import '../auth_validators.dart';
import '../data/auth_repository.dart';
import '../widgets/auth_scaffold.dart';

/// AUTH-04 Login with username or email.
///
/// Wrong credentials give one generic message (never "unknown user"), so
/// the screen does not reveal which accounts exist. An unverified account
/// is sent to email verification.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.passwordWasReset = false});

  /// Coming back from AUTH-07: confirm the change above the form.
  final bool passwordWasReset;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _fieldErrors = const {};
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      final account = await context.read<AuthRepository>().login(
        identifier: _identifier.text,
        password: _password.text,
      );
      if (!mounted) return;
      // The router sees the new session and opens the app.
      context.read<SessionController>().signedIn(account);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'EMAIL_NOT_VERIFIED') {
        final email = e.detail('email') as String? ?? _identifier.text.trim();
        context.push(
          Uri(
            path: AppRoutes.verifyEmail,
            queryParameters: {'email': email, 'resend': '1'},
          ).toString(),
        );
      } else {
        setState(() {
          _error = authErrorMessage(e);
          _fieldErrors = e.fieldErrors;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Log in',
      subtitle: 'Welcome back to MISE.',
      backLabel: 'Back',
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.passwordWasReset && _error == null) ...[
                  const SuccessBanner(
                    message: 'Password changed. Log in with your new password.',
                  ),
                  const SizedBox(height: MiseSpacing.md),
                ],
                if (_error != null) ...[
                  ErrorBanner(message: _error!),
                  const SizedBox(height: MiseSpacing.lg),
                ],
                MiseTextField(
                  label: 'Username or email',
                  controller: _identifier,
                  hint: 'alex_morgan or alex@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                  ],
                  validator: AuthValidators.identifier,
                  errorText: _fieldErrors['identifier'],
                ),
                const SizedBox(height: MiseSpacing.lg),
                MiseTextField(
                  label: 'Password',
                  controller: _password,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  validator: AuthValidators.loginPassword,
                  errorText: _fieldErrors['password'],
                  onSubmitted: (_) => _submit(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: MiseTextLink(
                    label: 'Forgot password?',
                    onTap: () => context.push(AppRoutes.forgotPassword),
                  ),
                ),
                const SizedBox(height: MiseSpacing.md),
                MiseButton(
                  label: 'Log in',
                  loading: _loading,
                  onPressed: _submit,
                ),
                const SizedBox(height: MiseSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('No account yet?', style: MiseText.bodySmall),
                    MiseTextLink(
                      label: 'Create account',
                      onTap: () => context.pushReplacement(AppRoutes.signUp),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
