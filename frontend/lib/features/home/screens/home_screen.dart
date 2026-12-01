import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';

/// Root "Home" tab (UI-08). The dashboard cards are built in the Home
/// objective; this is the tab's entry point.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: MiseSpacing.screenHorizontal,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: MiseSpacing.xl),
              Semantics(
                header: true,
                child: const Text('Home', style: MiseText.h1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
