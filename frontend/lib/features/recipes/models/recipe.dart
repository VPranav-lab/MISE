import '../../pantry/models/pantry_item.dart';

enum Difficulty {
  easy('Easy'),
  medium('Medium'),
  hard('Hard');

  const Difficulty(this.label);

  final String label;
}

/// One ingredient line of a recipe.
class RecipeIngredient {
  const RecipeIngredient({
    required this.name,
    required this.amountLabel,
    this.needed,
    this.unit,
  });

  /// Matched against pantry item names ("Milk" matches "Whole milk").
  final String name;

  /// As shown in the recipe: "2 pieces", "1 handful", "a pinch".
  final String amountLabel;

  /// Comparable amount in a pantry unit, when one exists (2 pieces of eggs,
  /// 0.2 L of milk). Null for amounts that cannot be measured against the
  /// pantry ("a pinch"): then having the item at all is enough.
  final double? needed;
  final PantryUnit? unit;
}

class RecipeStep {
  const RecipeStep({required this.title, required this.instruction});

  /// Short heading: "Beat the eggs".
  final String title;
  final String instruction;
}

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.minutes,
    required this.difficulty,
    required this.ingredients,
    required this.steps,
  });

  final String id;
  final String title;
  final int minutes;
  final Difficulty difficulty;
  final List<RecipeIngredient> ingredients;
  final List<RecipeStep> steps;

  /// "20 Min · Easy".
  String get meta => '$minutes Min · ${difficulty.label}';
}
