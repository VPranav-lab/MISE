import 'package:material_ui/material_ui.dart';

import '../pantry/models/pantry_status.dart';
import '../pantry/pantry_controller.dart';
import 'data/recipe_repository.dart';
import 'data/shopping_handoff.dart';
import 'models/recipe.dart';
import 'recipe_matcher.dart';

/// Filters of the "Filter recipes" dialog (D2). No dietary filters in D2.
enum RecipeFilter {
  all('All'),
  inMyPantry('In my pantry'),
  quickMeals('Quick meals');

  const RecipeFilter(this.label);

  final String label;
}

/// Quick meals take at most this many minutes.
const int kQuickMealMinutes = 20;

/// Suggestions of the Recipes screen, always computed from the current
/// pantry: when an item changes, the ranking and reasons update.
class RecipesController extends ChangeNotifier {
  // Callers write `recipes:`, `shopping:` and `pantry:`.
  RecipesController({
    required this._recipes,
    required this._shopping,
    required this._pantry,
  }) {
    _pantry.addListener(_onPantryChanged);
  }

  final RecipeRepository _recipes;
  final ShoppingHandoff _shopping;
  final PantryController _pantry;

  List<Recipe> _all = const [];
  List<RecipeMatch> _ranked = const [];
  bool _loading = false;
  String _query = '';
  RecipeFilter _filter = RecipeFilter.all;

  bool get loading => _loading;
  String get query => _query;
  RecipeFilter get filter => _filter;

  List<RecipeMatch> get visibleMatches {
    final q = _query.trim().toLowerCase();
    return _ranked.where((m) {
      final r = m.recipe;
      final matchesQuery =
          q.isEmpty ||
          r.title.toLowerCase().contains(q) ||
          r.ingredients.any((i) => i.name.toLowerCase().contains(q));
      if (!matchesQuery) return false;
      return switch (_filter) {
        RecipeFilter.all => true,
        RecipeFilter.inMyPantry => m.canCookNow,
        RecipeFilter.quickMeals => r.minutes <= kQuickMealMinutes,
      };
    }).toList();
  }

  RecipeMatch? matchFor(String recipeId) {
    for (final m in _ranked) {
      if (m.recipe.id == recipeId) return m;
    }
    return null;
  }

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    _all = await _recipes.list();
    _loading = false;
    _recompute();
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setFilter(RecipeFilter value) {
    _filter = value;
    notifyListeners();
  }

  /// Sends the missing ingredients of [match] to the shopping list and
  /// returns how many were added (already-listed ones are skipped).
  Future<int> addMissingToShopping(RecipeMatch match) {
    return _shopping.addMissing([
      for (final i in match.missing)
        MissingIngredient(
          name: i.ingredient.name,
          amountLabel: missingAmountLabel(i),
          recipeTitle: match.recipe.title,
        ),
    ]);
  }

  /// "1" egg still needed rather than the full "2 pieces".
  static String missingAmountLabel(IngredientMatch i) {
    final missing = i.missingAmount;
    final unit = i.ingredient.unit;
    if (missing == null || unit == null) return i.ingredient.amountLabel;
    return formatAmount(missing, unit);
  }

  void _onPantryChanged() => _recompute();

  void _recompute() {
    _ranked = rankRecipes(_all, _pantry.allItems, _pantry.now);
    notifyListeners();
  }

  @override
  void dispose() {
    _pantry.removeListener(_onPantryChanged);
    super.dispose();
  }
}
