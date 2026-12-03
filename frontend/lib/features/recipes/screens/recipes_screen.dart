import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_text_link.dart';
import '../../../widgets/molecules/recipe_card.dart';
import '../../../widgets/molecules/search_filter_bar.dart';
import '../../../widgets/molecules/section_header.dart';
import '../recipe_matcher.dart';
import '../recipes_controller.dart';
import '../widgets/recipe_filter_dialog.dart';
import '../widgets/recipe_quick_preview.dart';

/// Shows the result of sending missing items to the shopping list.
void showShoppingHandoffResult(BuildContext context, int added) {
  final text = added == 0
      ? 'These ingredients are already on your shopping list.'
      : added == 1
      ? '1 item added to your shopping list.'
      : '$added items added to your shopping list.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// UI-03 Recipes: suggestions ranked from the real pantry, each explained.
class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  RecipeQuickPreview? _preview;

  @override
  void dispose() {
    _preview?.close();
    super.dispose();
  }

  Future<void> _openFilter(RecipesController recipes) async {
    final chosen = await showRecipeFilterDialog(
      context,
      current: recipes.filter,
    );
    if (chosen != null) recipes.setFilter(chosen);
  }

  Future<void> _addMissing(RecipeMatch match) async {
    final added = await context.read<RecipesController>().addMissingToShopping(
      match,
    );
    if (mounted) showShoppingHandoffResult(context, added);
  }

  @override
  Widget build(BuildContext context) {
    final recipes = context.watch<RecipesController>();
    final matches = recipes.visibleMatches;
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
                child: const Text('Recipes', style: MiseText.h1),
              ),
              const SizedBox(height: MiseSpacing.md),
              SearchFilterBar(
                hint: 'Search recipes...',
                onChanged: recipes.setQuery,
                onFilterTap: () => _openFilter(recipes),
                filterActive: recipes.filter != RecipeFilter.all,
              ),
              const SizedBox(height: MiseSpacing.sm),
              SectionHeader(
                recipes.filter == RecipeFilter.all
                    ? 'Suggested recipes'
                    : recipes.filter.label,
              ),
              Expanded(
                child: recipes.loading
                    ? const Center(child: CircularProgressIndicator())
                    : matches.isEmpty
                    ? _NoResults(
                        onReset: () {
                          recipes.setFilter(RecipeFilter.all);
                          recipes.setQuery('');
                        },
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: MiseSpacing.xl),
                        itemCount: matches.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: MiseSpacing.md),
                        itemBuilder: (context, index) {
                          final m = matches[index];
                          return RecipeCard(
                            title: m.recipe.title,
                            meta: m.recipe.meta,
                            availability: m.availability,
                            reason: m.reason,
                            onView: () => context.push(
                              AppRoutes.recipeDetails(m.recipe.id),
                            ),
                            onAddMissing: m.canCookNow
                                ? null
                                : () => _addMissing(m),
                            onLongPressStart: (_) => _preview =
                                RecipeQuickPreview.show(context, m.recipe),
                            onLongPressEnd: (_) => _preview?.close(),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'No recipes match your search or filter.',
            style: MiseText.bodySmall,
          ),
          MiseTextLink(label: 'Show all recipes', onTap: onReset),
        ],
      ),
    );
  }
}
