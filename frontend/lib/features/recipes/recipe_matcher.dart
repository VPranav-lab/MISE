import '../pantry/models/pantry_item.dart';
import '../pantry/models/pantry_status.dart';
import 'models/recipe.dart';

/// How one ingredient compares with the pantry.
class IngredientMatch {
  const IngredientMatch({
    required this.ingredient,
    required this.available,
    this.missingAmount,
    this.expiringItem,
  });

  final RecipeIngredient ingredient;

  /// Enough of it is in the pantry (not expired).
  final bool available;

  /// How much is still needed, in the ingredient's unit, when part of it is
  /// in the pantry (e.g. 1 egg missing out of 2). Null if all or nothing.
  final double? missingAmount;

  /// The pantry item used that expires soon, if any.
  final PantryItem? expiringItem;
}

/// A recipe ranked against the current pantry, with its explanation (FR4:
/// "each suggestion says why it is shown and what is missing").
class RecipeMatch {
  const RecipeMatch({
    required this.recipe,
    required this.ingredients,
    required this.score,
    required this.reason,
    required this.details,
  });

  final Recipe recipe;
  final List<IngredientMatch> ingredients;
  final int score;

  /// Short line for the card: "uses spinach (expires tomorrow)".
  final String reason;

  /// Longer explanation for "WHY THIS RECIPE?".
  final String details;

  int get availableCount => ingredients.where((i) => i.available).length;
  int get missingCount => ingredients.length - availableCount;
  bool get canCookNow => missingCount == 0;
  List<IngredientMatch> get missing =>
      ingredients.where((i) => !i.available).toList();

  /// "Uses 2 pantry items" / "Missing 2 ingredients".
  String get availability => canCookNow
      ? 'Uses $availableCount pantry item${availableCount == 1 ? '' : 's'}'
      : 'Missing $missingCount ingredient${missingCount == 1 ? '' : 's'}';
}

/// True when a pantry item can stand for an ingredient: same name, or one
/// name contains the other as a word ("Whole milk" ↔ "Milk",
/// "Basmati rice" ↔ "Rice").
bool namesMatch(String pantryName, String ingredientName) {
  List<String> words(String s) => s
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final a = words(pantryName), b = words(ingredientName);
  if (a.isEmpty || b.isEmpty) return false;
  bool containsAll(List<String> big, List<String> small) =>
      small.every(big.contains);
  return containsAll(a, b) || containsAll(b, a);
}

IngredientMatch matchIngredient(
  RecipeIngredient ingredient,
  List<PantryItem> pantry,
  DateTime now,
) {
  final usable = pantry.where((item) {
    if (!namesMatch(item.name, ingredient.name) || item.quantity <= 0) {
      return false;
    }
    // Expired items are not counted: the user should check them first.
    return !statusesOf(item, now).contains(PantryStatus.expired);
  }).toList();

  if (usable.isEmpty) {
    return IngredientMatch(ingredient: ingredient, available: false);
  }

  PantryItem? expiring;
  for (final item in usable) {
    if (statusesOf(item, now).contains(PantryStatus.expiringSoon)) {
      expiring = item;
      break;
    }
  }

  final needed = ingredient.needed;
  final sameUnit = usable.where((i) => i.unit == ingredient.unit).toList();
  // Not measurable ("a pinch") or stored in another unit: having it is enough.
  if (needed == null || sameUnit.isEmpty) {
    return IngredientMatch(
      ingredient: ingredient,
      available: true,
      expiringItem: expiring,
    );
  }

  final have = sameUnit.fold<double>(0, (sum, i) => sum + i.quantity);
  if (have + 1e-9 >= needed) {
    return IngredientMatch(
      ingredient: ingredient,
      available: true,
      expiringItem: expiring,
    );
  }
  return IngredientMatch(
    ingredient: ingredient,
    available: false,
    missingAmount: needed - have,
  );
}

RecipeMatch matchRecipe(Recipe recipe, List<PantryItem> pantry, DateTime now) {
  final ingredients = [
    for (final i in recipe.ingredients) matchIngredient(i, pantry, now),
  ];
  final available = ingredients.where((i) => i.available).toList();
  final missing = ingredients.where((i) => !i.available).toList();
  final expiring = available.where((i) => i.expiringItem != null).toList();

  // Using food before it expires matters most, then cooking with what is
  // there; each missing ingredient costs a trip to the shop.
  final score = 5 * expiring.length + 2 * available.length - 3 * missing.length;

  String names(List<IngredientMatch> list) =>
      _joinNames([for (final i in list) i.ingredient.name.toLowerCase()]);

  final String reason;
  if (expiring.length == 1) {
    final item = expiring.single.expiringItem!;
    final when = expiryLabel(item, now)!.toLowerCase();
    reason = 'uses ${expiring.single.ingredient.name.toLowerCase()} ($when)';
  } else if (expiring.length > 1) {
    reason = 'uses ${names(expiring)} before they expire';
  } else if (missing.isEmpty) {
    reason = 'uses ingredients you have';
  } else if (available.isNotEmpty) {
    reason = 'uses some ingredients you have';
  } else {
    reason = 'a new idea for your shopping list';
  }

  final lines = <String>[
    if (available.isNotEmpty)
      'Uses ${names(available)} you already have.'
    else
      'None of the ingredients are in your pantry yet.',
    if (expiring.isNotEmpty)
      'Cooking it now uses food that expires soon and reduces waste.',
    if (missing.isNotEmpty) 'Missing: ${names(missing)}.',
  ];

  return RecipeMatch(
    recipe: recipe,
    ingredients: ingredients,
    score: score,
    reason: reason,
    details: lines.join('\n'),
  );
}

/// All recipes, best suggestion first; ties go to the quicker recipe.
List<RecipeMatch> rankRecipes(
  List<Recipe> recipes,
  List<PantryItem> pantry,
  DateTime now,
) {
  final matches = [for (final r in recipes) matchRecipe(r, pantry, now)];
  matches.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    return byScore != 0
        ? byScore
        : a.recipe.minutes.compareTo(b.recipe.minutes);
  });
  return matches;
}

/// "a", "a and b", "a, b and c".
String _joinNames(List<String> names) {
  if (names.length <= 1) return names.join();
  return '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
}
