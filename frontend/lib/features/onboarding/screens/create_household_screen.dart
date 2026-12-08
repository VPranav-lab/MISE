import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../../household/data/household_repository.dart';
import '../../household/household_controller.dart';
import 'onboarding_screen.dart';

/// "Create a household": a required name, then the creator becomes Admin.
///
/// Opened from the onboarding (then enters the household Pantry) and from
/// Home's Personal Use card (then [onDone] goes back to Home).
class CreateHouseholdScreen extends StatefulWidget {
  const CreateHouseholdScreen({
    super.key,
    this.onDone,
    this.backLabel = 'Back',
  });

  /// Called once the household exists. Null: finish the onboarding.
  ///
  /// It must not rely on this screen still being mounted: switching the
  /// session to the new workspace rebuilds every workspace page.
  final VoidCallback? onDone;
  final String backLabel;

  /// Same limit as the repository (and the backend column).
  static const maxNameLength = 100;

  @override
  State<CreateHouseholdScreen> createState() => _CreateHouseholdScreenState();
}

class _CreateHouseholdScreenState extends State<CreateHouseholdScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  static String? _validateName(String? value) {
    if ((value ?? '').trim().isEmpty) return 'Enter a household name.';
    return null;
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    final controller = context.read<HouseholdController>();
    final onDone = widget.onDone;
    try {
      // Switches the session to the new household workspace...
      await controller.createHousehold(_name.text);
      // ...then leaving onboarding sends the router to its Pantry.
      if (onDone != null) {
        onDone();
      } else if (mounted) {
        completeOnboarding(context);
      }
    } on HouseholdException catch (e) {
      if (mounted) setState(() => _error = e.error.message);
    } on Object {
      if (mounted) {
        setState(() => _error = 'Could not create the household. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.select<HouseholdController, bool>((c) => c.busy);
    return AuthScaffold(
      title: 'Create a household',
      subtitle:
          'Give your household a name. You can invite members by username '
          'from Home once it is created.',
      backLabel: widget.backLabel,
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
                label: 'Household name',
                isRequired: true,
                controller: _name,
                hint: 'e.g. Paradise Household',
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(
                    CreateHouseholdScreen.maxNameLength,
                  ),
                ],
                validator: _validateName,
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: MiseSpacing.xl),
              MiseButton(
                label: 'Create household',
                loading: busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
