import 'package:material_ui/material_ui.dart';

import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';

/// Root "List" tab (UI-06). Quick Shopping and the Monthly Plan are built
/// in the shopping objectives; this is the tab's entry point.
class ShoppingListScreen extends StatelessWidget {
  const ShoppingListScreen({super.key});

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
                child: const Text('Shopping List', style: MiseText.h1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
