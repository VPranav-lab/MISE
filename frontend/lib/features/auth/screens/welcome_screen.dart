import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../widgets/mise_logo.dart';

/// AUTH-01 Welcome: MISE identity, tagline, Create account and Log in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          // Scrollable but filling the screen, so it also works with very
          // large text sizes.
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(MiseSpacing.screenHorizontal),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight:
                    constraints.maxHeight - 2 * MiseSpacing.screenHorizontal,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Spacer(),
                    const MiseLogo(),
                    const SizedBox(height: MiseSpacing.lg),
                    const Text(
                      'Know what you have.\nCook what you can.\nWaste less.',
                      textAlign: TextAlign.center,
                      style: MiseText.body,
                    ),
                    const Spacer(flex: 2),
                    MiseButton(
                      label: 'Create account',
                      onPressed: () => context.push(AppRoutes.signUp),
                    ),
                    const SizedBox(height: MiseSpacing.md),
                    MiseButton(
                      label: 'Log in',
                      variant: MiseButtonVariant.secondary,
                      onPressed: () => context.push(AppRoutes.login),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
