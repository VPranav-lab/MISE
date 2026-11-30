import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../auth_error_messages.dart';
import '../auth_validators.dart';
import '../data/auth_repository.dart';
import '../widgets/auth_scaffold.dart';
import 'reset_code_screen.dart';

/// AUTH-07 New password. All sessions are revoked by the server; the user
/// then logs in again with the new password.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.args});

  /// Null when the screen is opened without a verified code (e.g. after
  /// the app was restarted): the user must start again.
  final ResetPasswordArgs? args;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _error;
  bool _mustRestart = false;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final args = widget.args!;
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await context.read<AuthRepository>().resetPassword(
        email: args.email,
        resetToken: args.resetToken,
        password: _password.text,
        confirmPassword: _confirm.text,
      );
      if (!mounted) return;
      context.go(
        Uri(
          path: AppRoutes.login,
          queryParameters: {'passwordReset': '1'},
        ).toString(),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = authErrorMessage(e);
        _mustRestart =
            e.code == 'INVALID_RESET_TOKEN' || e.code == 'RESET_TOKEN_EXPIRED';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _restart() => context.go(AppRoutes.forgotPassword);

  @override
  Widget build(BuildContext context) {
    if (widget.args == null) {
      return AuthScaffold(
        title: 'Choose a new password',
        backLabel: 'Back to Log in',
        onBack: () => context.go(AppRoutes.login),
        children: [
          const Text(
            'This reset session has ended. Please request a new code.',
            style: MiseText.bodySmall,
          ),
          const SizedBox(height: MiseSpacing.xl),
          MiseButton(label: 'Start again', onPressed: _restart),
        ],
      );
    }

    return AuthScaffold(
      title: 'Choose a new password',
      subtitle:
          'Choose a new password for ${widget.args!.email}. '
          'You will be signed out on all devices.',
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
                label: 'New password',
                helper: 'At least 12 characters.',
                controller: _password,
                obscure: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                validator: AuthValidators.newPassword,
              ),
              const SizedBox(height: MiseSpacing.lg),
              MiseTextField(
                label: 'Confirm new password',
                controller: _confirm,
                obscure: true,
                textInputAction: TextInputAction.done,
                validator: (v) =>
                    AuthValidators.confirmPassword(v, _password.text),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: MiseSpacing.xl),
              if (_mustRestart)
                MiseButton(label: 'Start again', onPressed: _restart)
              else
                MiseButton(
                  label: 'Save new password',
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
