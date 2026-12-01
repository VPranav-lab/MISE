import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../auth_error_messages.dart';
import '../auth_validators.dart';
import '../data/auth_repository.dart';
import '../widgets/auth_scaffold.dart';

/// AUTH-05 Forgot password: asks for the registered email and requests a
/// reset code. The next screen never confirms whether the account exists.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final email = _email.text.trim().toLowerCase();
      await context.read<AuthRepository>().forgotPassword(email);
      if (!mounted) return;
      context.push(
        Uri(
          path: AppRoutes.resetCode,
          queryParameters: {'email': email},
        ).toString(),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = authErrorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Forgot password',
      subtitle:
          'Enter the email of your MISE account. We will send you a '
          'code to choose a new password.',
      backLabel: 'Back to Log in',
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: MiseSpacing.lg),
              ],
              MiseTextField(
                label: 'Email',
                controller: _email,
                hint: 'alex@example.com',
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.email],
                validator: AuthValidators.email,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: MiseSpacing.xl),
              MiseButton(
                label: 'Send reset code',
                loading: _loading,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
