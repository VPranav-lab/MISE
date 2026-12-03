import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../widgets/mise_logo.dart';

/// Shown at launch while the stored session is checked.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MiseLogo(),
            SizedBox(height: MiseSpacing.xl),
            SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ),
      ),
    );
  }
}
