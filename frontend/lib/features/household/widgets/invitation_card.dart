import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../models/invitation.dart';

/// A received invitation: household name, inviter, Decline and Accept.
///
/// Used by the onboarding Join screen and, later, by the Home Personal Use
/// card. Both buttons are disabled while [enabled] is false (an answer is
/// being sent), which prevents accepting the same invitation twice.
class InvitationCard extends StatelessWidget {
  const InvitationCard({
    super.key,
    required this.invitation,
    required this.onAccept,
    required this.onDecline,
    this.enabled = true,
  });

  final Invitation invitation;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final inviter = invitation.inviter;
    return MiseCard(
      padding: const EdgeInsets.all(MiseSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(invitation.householdName, style: MiseText.h3),
          const SizedBox(height: MiseSpacing.xs),
          Text(
            'Invited by ${inviter.fullName} (@${inviter.username})',
            style: MiseText.bodySmall,
          ),
          const SizedBox(height: MiseSpacing.lg),
          Row(
            children: [
              Expanded(
                child: MiseButton(
                  label: 'Decline',
                  variant: MiseButtonVariant.secondary,
                  size: MiseButtonSize.small,
                  onPressed: enabled ? onDecline : null,
                ),
              ),
              const SizedBox(width: MiseSpacing.md),
              Expanded(
                child: MiseButton(
                  label: 'Accept',
                  size: MiseButtonSize.small,
                  onPressed: enabled ? onAccept : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
