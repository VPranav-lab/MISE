import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/data/local_pantry_repository.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/recipes/data/recipe_repository.dart';
import 'package:mise/features/recipes/models/recipe.dart';
import 'package:mise/features/recipes/recipe_matcher.dart';

final _now = DateTime(2026, 11, 30);
final _pantry = demoPantry(_now);

Recipe _recipe(String id) => demoRecipes.firstWhere((r) => r.id == id);

PantryItem _item(String name, double qty, PantryUnit unit, {int? expiresIn}) =>
    PantryItem(
      id: name,
      name: name,
      quantity: qty,
      unit: unit,
      storage: StorageLocation.fridge,
      expiryDate: expiresIn == null ? null : DateTime(2026, 11, 30 + expiresIn),
    );

void main() {
  test('namesMatch works on whole words', () {
    expect(namesMatch('Whole milk', 'Milk'), isTrue);
    expect(namesMatch('Basmati rice', 'rice'), isTrue);
    expect(namesMatch('Eggs', 'Eggs'), isTrue);
    expect(namesMatch('Spaghetti', 'Pasta'), isFalse);
    expect(namesMatch('Ricotta', 'Rice'), isFalse);
  });

  test('the omelette can be cooked now and uses what expires first', () {
    final m = matchRecipe(_recipe('spinach-egg-omelette'), _pantry, _now);
    expect(m.canCookNow, isTrue);
    expect(m.availability, 'Uses 3 pantry items');
    // Spinach (tomorrow) and milk (in 2 days) both expire soon.
    expect(m.reason, 'uses spinach and milk before they expire');
    expect(m.details, contains('reduces waste'));
  });

  test('the pasta lists exactly what is missing', () {
    final m = matchRecipe(_recipe('creamy-spinach-pasta'), _pantry, _now);
    expect(m.missing.map((i) => i.ingredient.name), ['Pasta', 'Garlic']);
    expect(m.availability, 'Missing 2 ingredients');
    expect(m.details, contains('Missing: pasta and garlic.'));
  });

  test('a partial quantity reports the missing amount', () {
    final m = matchIngredient(
      _recipe('spinach-egg-omelette').ingredients.first, // 2 eggs
      [_item('Eggs', 1, PantryUnit.pieces)],
      _now,
    );
    expect(m.available, isFalse);
    expect(m.missingAmount, 1);
  });

  test('expired and empty items do not count as available', () {
    final eggs = _recipe('spinach-egg-omelette').ingredients.first;
    expect(
      matchIngredient(eggs, [
        _item('Eggs', 6, PantryUnit.pieces, expiresIn: -1),
      ], _now).available,
      isFalse,
    );
    expect(
      matchIngredient(eggs, [
        _item('Eggs', 0, PantryUnit.pieces),
      ], _now).available,
      isFalse,
    );
  });

  test('ranking follows the D2 order: omelette, then pasta', () {
    final ranked = rankRecipes(demoRecipes, _pantry, _now);
    expect(ranked.take(2).map((m) => m.recipe.id), [
      'spinach-egg-omelette',
      'creamy-spinach-pasta',
    ]);
  });

  test('a single expiring ingredient is named with its date', () {
    final onlySpinachExpiring = [
      for (final i in _pantry)
        if (i.name != 'Milk') i,
      _item('Milk', 1, PantryUnit.liters, expiresIn: 10),
    ];
    final m = matchRecipe(
      _recipe('spinach-egg-omelette'),
      onlySpinachExpiring,
      _now,
    );
    expect(m.reason, 'uses spinach (expires tomorrow)');
  });

  test('ranking reacts to the pantry: no spinach, no spinach reason', () {
    final noSpinach = _pantry.where((i) => i.name != 'Spinach').toList();
    final m = matchRecipe(_recipe('spinach-egg-omelette'), noSpinach, _now);
    expect(m.canCookNow, isFalse);
    expect(m.reason, isNot(contains('spinach (')));
  });
}
