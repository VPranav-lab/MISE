import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/molecules/success_banner.dart';
import '../models/shopping_item.dart';
import '../widgets/quick_add_bar.dart';
import '../widgets/shopping_mode_selector.dart';
import '../widgets/shopping_sections.dart';
import 'shopping_item_form_screen.dart';

/// Root "List" tab, Quick Shopping (UI-06): quick add, then the sections
/// TO BUY, ASSIGNED / CLAIMED (household only) and PURCHASED — ADD TO
/// PANTRY, each card with the action matching its status and role.
class ShoppingListScreen extends StatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> {
  /// Confirmation shown at the top after a form.
  String? _banner;

  void _showBanner(String message) {
    if (mounted) setState(() => _banner = message);
  }

  Future<void> _openForm(ShoppingItemFormArgs args) async {
    final message = await context.push<String>(
      AppRoutes.shoppingItem,
      extra: args,
    );
    if (message != null) _showBanner(message);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xl,
          ),
          children: [
            Semantics(
              header: true,
              child: const Text('Shopping List', style: MiseText.h1),
            ),
            const SizedBox(height: MiseSpacing.lg),
            ShoppingModeSelector(
              selected: ShoppingListType.quick,
              // The Monthly Plan is a secondary page above the tab bar; its
              // back link returns here.
              onSelected: (_) => context.push(AppRoutes.monthlyPlan),
            ),
            const SizedBox(height: MiseSpacing.lg),
            QuickAddBar(
              onAdd: (name) =>
                  _openForm(ShoppingItemFormArgs(initialName: name)),
            ),
            const SizedBox(height: MiseSpacing.sm),
            const Text(
              'Recipe ingredients can also be added from Recipes.',
              style: MiseText.caption,
            ),
            if (_banner != null) ...[
              const SizedBox(height: MiseSpacing.sm),
              SuccessBanner(message: _banner!),
            ],
            const SizedBox(height: MiseSpacing.sm),
            ShoppingSectionsView(
              list: ShoppingListType.quick,
              onMessage: _showBanner,
            ),
          ],
        ),
      ),
    );
  }
}
