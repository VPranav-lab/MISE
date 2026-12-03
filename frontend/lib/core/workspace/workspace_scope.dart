import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/pantry/data/local_pantry_repository.dart';
import '../../features/pantry/data/pantry_repository.dart';
import '../../features/pantry/pantry_controller.dart';
import '../../features/recipes/data/recipe_repository.dart';
import '../../features/recipes/data/shopping_handoff.dart';
import '../../features/recipes/recipes_controller.dart';
import '../session/session_controller.dart';

/// Provides the data controllers of the active workspace (Pantry, Recipes)
/// to every page below it. Frontend B's shell can wrap its tabs with it.
///
/// Keyed by workspace: joining or leaving a household creates fresh
/// controllers, so data of one workspace is never shown in another.
class WorkspaceScope extends StatelessWidget {
  const WorkspaceScope({
    super.key,
    required this.child,
    this.pantryRepositoryBuilder,
    this.recipeRepository = const LocalRecipeRepository(),
  });

  final Widget child;

  /// Lets tests inject repositories.
  final PantryRepository Function(String workspaceId)? pantryRepositoryBuilder;
  final RecipeRepository recipeRepository;

  @override
  Widget build(BuildContext context) {
    final workspaceId =
        context.select<SessionController, String?>(
          (s) => s.account?.workspace.workspaceId,
        ) ??
        'none';
    final prefs = SharedPreferencesAsync();
    return KeyedSubtree(
      key: ValueKey(workspaceId),
      child: ChangeNotifierProvider<PantryController>(
        create: (_) => PantryController(
          pantryRepositoryBuilder?.call(workspaceId) ??
              LocalPantryRepository(prefs: prefs, workspaceId: workspaceId),
        )..load(),
        child: ChangeNotifierProvider<RecipesController>(
          // Recipes follow the pantry provided just above.
          create: (context) => RecipesController(
            recipes: recipeRepository,
            shopping: LocalShoppingHandoff(
              prefs: prefs,
              workspaceId: workspaceId,
            ),
            pantry: context.read<PantryController>(),
          )..load(),
          child: child,
        ),
      ),
    );
  }
}
