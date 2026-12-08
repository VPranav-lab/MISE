import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/error_banner.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../../household/data/household_repository.dart';
import '../../household/household_controller.dart';
import '../../household/models/invitation.dart';
import '../../household/widgets/invitation_card.dart';
import 'onboarding_screen.dart';

/// "Join a household": the invitations received by username. Accept makes
/// the user a Member; Decline removes the invitation and leaves the user on
/// this screen.
///
/// Opened from the onboarding (Accept then enters the household Pantry) and
/// from Home's Personal Use card (then [onDone] goes back to Home).
class JoinHouseholdScreen extends StatefulWidget {
  const JoinHouseholdScreen({super.key, this.onDone, this.backLabel = 'Back'});

  /// Called once an invitation is accepted. Null: finish the onboarding.
  /// Must not rely on this screen still being mounted (see
  /// `CreateHouseholdScreen.onDone`).
  final VoidCallback? onDone;
  final String backLabel;

  @override
  State<JoinHouseholdScreen> createState() => _JoinHouseholdScreenState();
}

class _JoinHouseholdScreenState extends State<JoinHouseholdScreen> {
  String? _error;

  Future<void> _respond(Invitation invitation, {required bool accept}) async {
    setState(() => _error = null);
    final controller = context.read<HouseholdController>();
    final onDone = widget.onDone;
    try {
      await controller.respond(invitation, accept: accept);
      if (!accept) return;
      if (onDone != null) {
        onDone();
      } else if (mounted) {
        completeOnboarding(context);
      }
    } on HouseholdException catch (e) {
      if (mounted) setState(() => _error = e.error.message);
    } on Object {
      if (mounted) {
        setState(() => _error = 'Could not answer the invitation. Try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HouseholdController>();
    return AuthScaffold(
      title: 'Join a household',
      subtitle: 'Invitations sent to @${controller.me.username}.',
      backLabel: widget.backLabel,
      children: [
        if (_error != null) ...[
          ErrorBanner(message: _error!),
          const SizedBox(height: MiseSpacing.lg),
        ],
        ..._content(controller),
      ],
    );
  }

  List<Widget> _content(HouseholdController controller) {
    if (controller.loading) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (controller.loadError != null) {
      return [
        ErrorBanner(message: controller.loadError!),
        const SizedBox(height: MiseSpacing.lg),
        MiseButton(
          label: 'Try again',
          variant: MiseButtonVariant.secondary,
          onPressed: controller.load,
        ),
      ];
    }
    if (controller.incoming.isEmpty) {
      return [_EmptyInvitations(username: controller.me.username)];
    }
    return [
      for (final invitation in controller.incoming) ...[
        InvitationCard(
          invitation: invitation,
          enabled: !controller.busy,
          onAccept: () => _respond(invitation, accept: true),
          onDecline: () => _respond(invitation, accept: false),
        ),
        const SizedBox(height: MiseSpacing.md),
      ],
    ];
  }
}

/// No pending invitation: explains how to get one.
class _EmptyInvitations extends StatelessWidget {
  const _EmptyInvitations({required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    return MiseCard(
      padding: const EdgeInsets.all(MiseSpacing.xl),
      child: Column(
        children: [
          const Icon(Icons.mail_outline, color: MiseColors.textMuted, size: 32),
          const SizedBox(height: MiseSpacing.md),
          Text(
            'No invitations yet',
            style: MiseText.h3,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: MiseSpacing.xs),
          Text(
            'Ask your household Admin to invite your username '
            '@$username, then come back here.',
            style: MiseText.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
