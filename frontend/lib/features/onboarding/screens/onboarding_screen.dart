import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/mise_dialog.dart';
import '../../auth/widgets/auth_scaffold.dart';
import '../../household/data/household_repository.dart';
import '../../household/household_controller.dart';
import '../widgets/onboarding_choice_card.dart';
import 'create_household_screen.dart';
import 'join_household_screen.dart';

/// Three-option onboarding (handover p. 16), shown once after sign-up and
/// email verification: Create a household, Join a household, Personal use.
///
/// Create and Join are pushed on top of this route with [Navigator.push]
/// instead of having their own paths: the session redirect keeps a user
/// who has not chosen yet on `/onboarding`, so sub-paths would bounce back.
/// When the choice is done, `onboardingCompleted()` makes the router leave
/// for the Pantry, which also removes the pushed pages.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // Loading right away fills the Join card's invitation count.
      create: (context) => HouseholdController(
        repository: context.read<HouseholdRepository>(),
        session: context.read<SessionController>(),
      )..load(),
      child: const _OnboardingChoices(),
    );
  }
}

/// Finishes onboarding: the session already holds the right workspace
/// (personal, or the household just created or joined).
void completeOnboarding(BuildContext context) {
  final session = context.read<SessionController>();
  session.onboardingCompleted(session.account!);
}

class _OnboardingChoices extends StatelessWidget {
  const _OnboardingChoices();

  // Local to onboarding, so Frontend A's MiseIcons stays untouched.
  static const _createIcon = Icons.add_home_outlined;
  static const _joinIcon = Icons.group_add_outlined;
  static const _personalIcon = Icons.person_outline;

  void _open(BuildContext context, Widget page) {
    // The pushed page is not below this provider in the widget tree (it is
    // a sibling route in the Navigator), so the controller is handed over.
    final controller = context.read<HouseholdController>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChangeNotifierProvider.value(value: controller, child: page),
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final session = context.read<SessionController>();
    final confirmed = await showConfirmDialog(
      context,
      message: 'Log out of MISE?',
      confirmLabel: 'Log out',
      destructive: false,
    );
    if (confirmed) await session.logout();
  }

  @override
  Widget build(BuildContext context) {
    final pending = context.select<HouseholdController, int>(
      (c) => c.incoming.length,
    );
    return AuthScaffold(
      title: 'How would you like to use MISE?',
      subtitle:
          'Share a pantry and shopping list with the people you live '
          'with, or keep everything to yourself. You can change this '
          'later from Home.',
      children: [
        OnboardingChoiceCard(
          icon: _createIcon,
          title: 'Create a household',
          description:
              'Start a shared space and invite the people you live with. '
              'You will be its Admin.',
          onTap: () => _open(context, const CreateHouseholdScreen()),
        ),
        const SizedBox(height: MiseSpacing.md),
        OnboardingChoiceCard(
          icon: _joinIcon,
          title: 'Join a household',
          description: 'Accept an invitation sent to your username.',
          badge: switch (pending) {
            0 => null,
            1 => '1 invitation waiting',
            _ => '$pending invitations waiting',
          },
          onTap: () => _open(context, const JoinHouseholdScreen()),
        ),
        const SizedBox(height: MiseSpacing.md),
        OnboardingChoiceCard(
          icon: _personalIcon,
          title: 'Personal use',
          description:
              'Continue for personal use. Your pantry and lists stay '
              'private.',
          onTap: () => completeOnboarding(context),
        ),
        const SizedBox(height: MiseSpacing.xl),
        Center(
          child: MiseTextLink(label: 'Log out', onTap: () => _logout(context)),
        ),
      ],
    );
  }
}
