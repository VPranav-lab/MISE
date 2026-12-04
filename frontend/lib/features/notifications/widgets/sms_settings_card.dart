import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_text_field.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../models/sms_settings.dart';
import '../sms_settings_controller.dart';

/// NOTIFICATION SETTINGS card of Home (UI-08): "SMS alerts" switch and the
/// user's single mobile number ("Add Number", then "Update Number").
///
/// Reads [SmsSettingsController] from the tree.
class SmsSettingsCard extends StatefulWidget {
  const SmsSettingsCard({super.key});

  @override
  State<SmsSettingsCard> createState() => _SmsSettingsCardState();
}

class _SmsSettingsCardState extends State<SmsSettingsCard> {
  final _number = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Re-check the number at every keystroke to enable the button.
    _number.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveNumber(SmsSettingsController sms) async {
    final updating = sms.settings.hasNumber;
    try {
      await sms.saveNumber(_number.text);
      _number.clear();
      if (mounted) {
        _snack(updating ? 'Mobile number updated.' : 'Mobile number saved.');
      }
    } on Object {
      if (mounted) _snack('Could not save the number. Try again.');
    }
  }

  Future<void> _toggle(SmsSettingsController sms, bool on) async {
    try {
      await sms.setEnabled(on);
    } on Object {
      if (mounted) _snack('Could not change SMS alerts. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sms = context.watch<SmsSettingsController>();
    final settings = sms.settings;
    final text = _number.text.trim();
    final normalized = PhoneNumbers.normalize(text);
    // Same number again: nothing to update.
    final canSave =
        !sms.busy &&
        !sms.loading &&
        normalized != null &&
        normalized != settings.phoneNumber;

    return MiseCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // One semantic node: "SMS alerts, switch, off".
          MergeSemantics(
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SMS alerts', style: MiseText.h3),
                      SizedBox(height: 2),
                      Text(
                        'Receive alerts for low stock and expiry',
                        style: MiseText.caption,
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: settings.enabled,
                  // Disabled (null) until a number is saved.
                  onChanged: settings.hasNumber && !sms.busy
                      ? (on) => _toggle(sms, on)
                      : null,
                ),
              ],
            ),
          ),
          if (!settings.hasNumber && !sms.loading) ...[
            const SizedBox(height: MiseSpacing.xs),
            const Text(
              'Add a mobile number to turn on SMS alerts.',
              style: MiseText.caption,
            ),
          ],
          if (sms.loadError != null) ...[
            const SizedBox(height: MiseSpacing.xs),
            Text(sms.loadError!, style: MiseText.caption),
          ],
          const SizedBox(height: MiseSpacing.lg),
          if (settings.hasNumber) ...[
            Text('Saved number', style: MiseText.caption),
            const SizedBox(height: 2),
            Text(settings.phoneNumber!, style: MiseText.body),
            const SizedBox(height: MiseSpacing.md),
          ],
          MiseTextField(
            label: settings.hasNumber ? 'New mobile number' : 'Mobile number',
            hint: 'Enter phone number',
            controller: _number,
            enabled: !sms.busy,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumber],
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[\d+\s\-.()]')),
            ],
            // Only complain once something was typed.
            errorText: text.isNotEmpty && normalized == null
                ? PhoneNumbers.invalidMessage
                : null,
            onSubmitted: (_) {
              if (canSave) _saveNumber(sms);
            },
          ),
          const SizedBox(height: MiseSpacing.sm),
          MiseButton(
            label: settings.hasNumber ? 'Update Number' : 'Add Number',
            loading: sms.busy,
            onPressed: canSave ? () => _saveNumber(sms) : null,
          ),
        ],
      ),
    );
  }
}
