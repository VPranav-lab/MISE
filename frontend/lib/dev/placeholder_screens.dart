import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/router/app_routes.dart';
import '../core/session/session_controller.dart';
import '../core/theme/mise_spacing.dart';
import '../core/theme/mise_text.dart';
import '../widgets/atoms/mise_button.dart';
import 'theme_gallery_page.dart';

/// Temporary stand-in for Frontend B's three-option onboarding.
class OnboardingPlaceholder extends StatelessWidget {
  const OnboardingPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionController>();
    return _Placeholder(
      title: 'How would you like to use MISE?',
      text: 'Onboarding (Frontend B) will be plugged in here.',
      actions: [
        MiseButton(
          label: 'Continue for personal use',
          onPressed: () => session.onboardingCompleted(session.account!),
        ),
      ],
    );
  }
}

/// Debug-only menu (log out, design gallery) until Frontend B's Account
/// Settings exist. Reachable from an icon shown only in debug builds.
class DevMenuPage extends StatelessWidget {
  const DevMenuPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final user = session.account?.user;
    return _Placeholder(
      title: 'Hello ${user?.firstName ?? ''}',
      text:
          'Signed in as @${user?.username ?? '?'}. '
          'Developer menu (debug builds only).',
      actions: [
        // Until Frontend B's bottom bar exists.
        MiseButton(
          label: 'Open Recipes',
          variant: MiseButtonVariant.secondary,
          onPressed: () => context.go(AppRoutes.recipes),
        ),
        const SizedBox(height: MiseSpacing.md),
        MiseButton(
          label: 'Open design gallery',
          variant: MiseButtonVariant.secondary,
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ThemeGalleryPage()),
          ),
        ),
        const SizedBox(height: MiseSpacing.md),
        MiseButton(label: 'Log out', onPressed: session.logout),
      ],
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.title,
    required this.text,
    required this.actions,
  });

  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(MiseSpacing.screenHorizontal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: MiseText.h1),
              const SizedBox(height: MiseSpacing.sm),
              Text(text, style: MiseText.bodySmall),
              const Spacer(),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}
