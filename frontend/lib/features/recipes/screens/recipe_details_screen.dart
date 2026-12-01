import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/image_placeholder.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/ingredient_row.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../../../widgets/molecules/recipe_card.dart';
import '../../../widgets/molecules/section_header.dart';
import '../recipes_controller.dart';
import 'recipes_screen.dart';

/// UI-04 Recipe Details: summary, why it is suggested, ingredients with
/// In pantry / Missing, add missing to the list, and Start Cooking.
class RecipeDetailsScreen extends StatelessWidget {
  const RecipeDetailsScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  Widget build(BuildContext context) {
    final recipes = context.watch<RecipesController>();
    final match = recipes.matchFor(recipeId);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.lg,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xxl,
          ),
          children: [
            const BackLink(label: 'Back to Recipes'),
            const SizedBox(height: MiseSpacing.sm),
            if (match == null)
              Text(
                recipes.loading ? 'Loading…' : 'This recipe was not found.',
                style: MiseText.bodySmall,
              )
            else ...[
              MiseCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ImagePlaceholder(size: 80),
                        const SizedBox(width: MiseSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Semantics(
                                header: true,
                                child: Text(
                                  match.recipe.title,
                                  style: MiseText.h3,
                                ),
                              ),
                              Text(match.recipe.meta, style: MiseText.caption),
                              Text(match.availability, style: MiseText.caption),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: MiseSpacing.md),
                    ReasonBanner(text: 'Why suggested: ${match.reason}'),
                  ],
                ),
              ),
              const SectionHeader('Why this recipe?'),
              MiseCard(child: Text(match.details, style: MiseText.bodySmall)),
              const SectionHeader('Ingredients'),
              for (final i in match.ingredients) ...[
                IngredientRow(
                  name: i.ingredient.name,
                  amount: i.missingAmount == null
                      ? i.ingredient.amountLabel
                      : '${i.ingredient.amountLabel} · '
                            '${RecipesController.missingAmountLabel(i)} missing',
                  inPantry: i.available,
                ),
                const SizedBox(height: MiseSpacing.sm),
              ],
              const SizedBox(height: MiseSpacing.sm),
              if (!match.canCookNow) ...[
                MiseButton(
                  label: 'Add missing ingredients to List',
                  variant: MiseButtonVariant.secondary,
                  onPressed: () async {
                    final added = await recipes.addMissingToShopping(match);
                    if (context.mounted) {
                      showShoppingHandoffResult(context, added);
                    }
                  },
                ),
                const SizedBox(height: MiseSpacing.md),
              ],
              MiseButton(
                label: 'Start Cooking',
                onPressed: () =>
                    context.push(AppRoutes.cooking(match.recipe.id)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
