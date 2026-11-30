import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/session/session_controller.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../widgets/mise_logo.dart';

/// A session is stored but the server could not confirm it (offline,
/// backend down). The user is not logged out: they can retry, or choose to
/// log out explicitly.
class UnreachableScreen extends StatefulWidget {
  const UnreachableScreen({super.key});

  @override
  State<UnreachableScreen> createState() => _UnreachableScreenState();
}

class _UnreachableScreenState extends State<UnreachableScreen> {
  bool _retrying = false;

  Future<void> _retry() async {
    setState(() => _retrying = true);
    // On success the router leaves this screen by itself.
    await context.read<SessionController>().restore();
    if (mounted) setState(() => _retrying = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(MiseSpacing.screenHorizontal),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const MiseLogo(size: 72),
              const SizedBox(height: MiseSpacing.xl),
              const Text(
                "Can't reach MISE",
                textAlign: TextAlign.center,
                style: MiseText.h2,
              ),
              const SizedBox(height: MiseSpacing.sm),
              const Text(
                'Check your internet connection, then try again. '
                'You are still signed in.',
                textAlign: TextAlign.center,
                style: MiseText.bodySmall,
              ),
              const Spacer(),
              MiseButton(
                label: 'Try again',
                loading: _retrying,
                onPressed: _retry,
              ),
              const SizedBox(height: MiseSpacing.md),
              MiseButton(
                label: 'Log out',
                variant: MiseButtonVariant.secondary,
                onPressed: _retrying
                    ? null
                    : () => context.read<SessionController>().logout(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
