import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/mise_card.dart';

/// Account Settings, opened by Home's gear (handover p. 16).
///
/// First version: shows the account and lets the user log out through the
/// shared session interface. Editing the profile, email (with OTP) and
/// password comes with the Account Settings objective.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    // Null for one frame while logging out, before the redirect.
    final user = session.account?.user;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.lg,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
          ),
          children: [
            const BackLink(label: 'Back to Home'),
            const SizedBox(height: MiseSpacing.sm),
            Semantics(
              header: true,
              child: const Text('Account Settings', style: MiseText.h1),
            ),
            const SizedBox(height: MiseSpacing.lg),
            if (user != null)
              MiseCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${user.firstName} ${user.lastName}',
                      style: MiseText.h3,
                    ),
                    Text('@${user.username}', style: MiseText.caption),
                    Text(user.email, style: MiseText.caption),
                  ],
                ),
              ),
            const SizedBox(height: MiseSpacing.xl),
            MiseButton(
              label: 'Log out',
              variant: MiseButtonVariant.secondary,
              // The router sends the user to Welcome once signed out.
              onPressed: user == null ? null : session.logout,
            ),
          ],
        ),
      ),
    );
  }
}
