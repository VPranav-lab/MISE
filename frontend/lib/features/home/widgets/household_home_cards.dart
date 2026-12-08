import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/status_badge.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../auth/models/workspace_info.dart';
import '../../household/data/household_repository.dart';
import '../../household/household_controller.dart';
import '../../household/household_labels.dart';
import '../../household/models/invitation.dart';
import '../../household/widgets/invitation_card.dart';
import 'home_cards.dart';

/// Household members' card on Home: name, role, member count and
/// Manage Household (handover p. 14).
class HouseholdSummaryCard extends StatelessWidget {
  const HouseholdSummaryCard({super.key, required this.household});

  /// From the session, so the name and role show before the load ends.
  final HouseholdInfo household;

  @override
  Widget build(BuildContext context) {
    final count = context.select<HouseholdController, int?>(
      (c) => c.household?.memberCount,
    );
    final role = roleLabel(household.role);
    return HomeActionCard(
      caption: 'Your household',
      title: household.name,
      details: [count == null ? role : '$role · ${memberCountLabel(count)}'],
      actionLabel: 'Manage Household',
      onAction: () => context.push(AppRoutes.householdManagement),
    );
  }
}

/// Personal users' part of Home, in place of the household card: Create
/// Household, Join Household, and the invitations they received, which
/// they can answer right here.
class PersonalUseSection extends StatelessWidget {
  const PersonalUseSection({super.key});

  Future<void> _respond(
    BuildContext context,
    Invitation invitation, {
    required bool accept,
  }) async {
    // The messenger sits above the router, so it outlives Home, which is
    // rebuilt for the household workspace when an invitation is accepted.
    final messenger = ScaffoldMessenger.of(context);
    final controller = context.read<HouseholdController>();
    String message;
    try {
      await controller.respond(invitation, accept: accept);
      message = accept
          ? 'You joined ${invitation.householdName}.'
          : 'Invitation declined.';
    } on HouseholdException catch (e) {
      message = e.message;
    } on Object {
      message = 'Could not answer the invitation. Try again.';
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<HouseholdController>();
    final incoming = controller.incoming;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader('Personal use'),
        MiseCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Your pantry and lists are private',
                style: MiseText.h3,
              ),
              const SizedBox(height: 2),
              const Text(
                'Create a household to share them with the people you live '
                'with, or join one you were invited to.',
                style: MiseText.caption,
              ),
              const SizedBox(height: MiseSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: MiseButton(
                      label: 'Create Household',
                      size: MiseButtonSize.small,
                      onPressed: () => context.push(AppRoutes.createHousehold),
                    ),
                  ),
                  const SizedBox(width: MiseSpacing.md),
                  Expanded(
                    child: MiseButton(
                      label: 'Join Household',
                      variant: MiseButtonVariant.secondary,
                      size: MiseButtonSize.small,
                      onPressed: () => context.push(AppRoutes.joinHousehold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SectionHeader(
          'Your invitations',
          trailing: incoming.isEmpty
              ? null
              : StatusBadge(
                  label: pendingLabel(incoming.length),
                  tone: BadgeTone.warning,
                ),
        ),
        if (controller.loadError != null)
          MiseCard(
            child: Text(controller.loadError!, style: MiseText.bodySmall),
          )
        else if (incoming.isEmpty)
          MiseCard(
            child: Text(
              controller.loading
                  ? 'Loading your invitations...'
                  : 'No pending invitations. A household Admin can invite '
                        'you with your username @${controller.me.username}.',
              style: MiseText.bodySmall,
            ),
          )
        else
          for (final (index, invitation) in incoming.indexed) ...[
            if (index > 0) const SizedBox(height: MiseSpacing.sm),
            InvitationCard(
              invitation: invitation,
              enabled: !controller.busy,
              onAccept: () => _respond(context, invitation, accept: true),
              onDecline: () => _respond(context, invitation, accept: false),
            ),
          ],
      ],
    );
  }
}
