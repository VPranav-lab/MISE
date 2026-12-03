import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../auth_error_messages.dart';
import '../auth_validators.dart';
import '../data/auth_repository.dart';
import '../widgets/auth_scaffold.dart';

/// AUTH-02 Sign Up. The phone number is not asked here: it is optional and
/// collected later in the SMS settings (handover p. 11).
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _loading = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void dispose() {
    for (final c in [
      _firstName,
      _lastName,
      _username,
      _email,
      _password,
      _confirm,
    ]) {
      c.dispose();
    }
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
      await context.read<AuthRepository>().register(
        firstName: _firstName.text,
        lastName: _lastName.text,
        username: _username.text,
        email: _email.text,
        password: _password.text,
        confirmPassword: _confirm.text,
      );
      if (!mounted) return;
      // Replace Sign Up: going back from verification returns to Welcome,
      // not to a form for an account that already exists.
      context.pushReplacement(
        Uri(
          path: AppRoutes.verifyEmail,
          queryParameters: {'email': _email.text.trim().toLowerCase()},
        ).toString(),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = {
          ...e.fieldErrors,
          if (e.code == 'USERNAME_ALREADY_EXISTS')
            'username': authErrorMessage(e),
          if (e.code == 'EMAIL_ALREADY_EXISTS') 'email': authErrorMessage(e),
        };
        // Duplicate errors are shown under their field only.
        _error = e.code.endsWith('_ALREADY_EXISTS')
            ? null
            : authErrorMessage(e);
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: MiseSpacing.lg);
    return AuthScaffold(
      title: 'Create account',
      subtitle: 'Start sharing your pantry.',
      backLabel: 'Back',
      children: [
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[ErrorBanner(message: _error!), gap],
                MiseTextField(
                  label: 'First name',
                  isRequired: true,
                  controller: _firstName,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.givenName],
                  validator: (v) => AuthValidators.name(v, label: 'First name'),
                  errorText: _fieldErrors['firstName'],
                ),
                gap,
                MiseTextField(
                  label: 'Last name',
                  isRequired: true,
                  controller: _lastName,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.familyName],
                  validator: (v) => AuthValidators.name(v, label: 'Last name'),
                  errorText: _fieldErrors['lastName'],
                ),
                gap,
                MiseTextField(
                  label: 'Username',
                  isRequired: true,
                  helper: 'Household members invite you with this name.',
                  controller: _username,
                  hint: 'alex_morgan',
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newUsername],
                  validator: AuthValidators.username,
                  errorText: _fieldErrors['username'],
                ),
                gap,
                MiseTextField(
                  label: 'Email',
                  isRequired: true,
                  controller: _email,
                  hint: 'alex@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: AuthValidators.email,
                  errorText: _fieldErrors['email'],
                ),
                gap,
                MiseTextField(
                  label: 'Password',
                  isRequired: true,
                  helper: 'At least 12 characters.',
                  controller: _password,
                  obscure: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: AuthValidators.newPassword,
                  errorText: _fieldErrors['password'],
                ),
                gap,
                MiseTextField(
                  label: 'Confirm password',
                  isRequired: true,
                  controller: _confirm,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  validator: (v) =>
                      AuthValidators.confirmPassword(v, _password.text),
                  errorText: _fieldErrors['confirmPassword'],
                  onSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: MiseSpacing.xl),
                MiseButton(
                  label: 'Create account',
                  loading: _loading,
                  onPressed: _submit,
                ),
                gap,
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Already have an account?',
                      style: MiseText.bodySmall,
                    ),
                    MiseTextLink(
                      label: 'Log in',
                      onTap: () => context.pushReplacement(AppRoutes.login),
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
