import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/pantry/data/local_pantry_repository.dart';
import 'package:mise/features/pantry/data/pantry_repository.dart';
import 'package:mise/features/pantry/models/pantry_item.dart';
import 'package:mise/features/pantry/pantry_controller.dart';
import 'package:mise/features/recipes/data/recipe_repository.dart';
import 'package:mise/features/recipes/data/shopping_handoff.dart';
import 'package:mise/features/recipes/recipes_controller.dart';

final _today = DateTime(2026, 11, 30);

class _MemoryPantry implements PantryRepository {
  _MemoryPantry(this.items);
  List<PantryItem> items;

  @override
  Future<List<PantryItem>> list() async => [...items];
  @override
  Future<AddResult> add(PantryItemDraft d) async {
    final item = d.toItem('x${items.length}');
    items = [...items, item];
    return AddResult(item, merged: false);
  }

  @override
  Future<PantryItem> updateQuantity(String id, double q) async {
    final i = items.indexWhere((e) => e.id == id);
    return items[i] = items[i].copyWith(quantity: q);
  }

  @override
  Future<void> delete(String id) async =>
      items = items.where((e) => e.id != id).toList();
}

class _RecordingShopping implements ShoppingHandoff {
  final received = <MissingIngredient>[];
  @override
  Future<int> addMissing(List<MissingIngredient> items) async {
    received.addAll(items);
    return items.length;
  }
}

void main() {
  late PantryController pantry;
  late RecipesController recipes;
  late _RecordingShopping shopping;

  setUp(() async {
    pantry = PantryController(
      _MemoryPantry(demoPantry(_today)),
      clock: () => _today,
    );
    await pantry.load();
    shopping = _RecordingShopping();
    recipes = RecipesController(
      recipes: const LocalRecipeRepository(),
      shopping: shopping,
      pantry: pantry,
    );
    await recipes.load();
  });

  tearDown(() => recipes.dispose());

  List<String> ids() => recipes.visibleMatches.map((m) => m.recipe.id).toList();

  test('filters: in my pantry and quick meals', () {
    recipes.setFilter(RecipeFilter.inMyPantry);
    expect(ids(), contains('spinach-egg-omelette'));
    expect(ids(), isNot(contains('creamy-spinach-pasta')));

    recipes.setFilter(RecipeFilter.quickMeals);
    expect(ids(), isNot(contains('vegetable-rice-soup')));
    expect(ids(), contains('french-toast'));
  });

  test('search matches titles and ingredients', () {
    recipes.setQuery('garlic');
    expect(ids(), ['creamy-spinach-pasta']);
  });

  test('suggestions update when the pantry changes', () async {
    expect(recipes.matchFor('spinach-egg-omelette')!.canCookNow, isTrue);
    await pantry.delete('demo-spinach');
    expect(recipes.matchFor('spinach-egg-omelette')!.canCookNow, isFalse);
  });

  test('missing items are sent with the amount still needed', () async {
    await pantry.changeQuantity('demo-eggs', 1);
    final omelette = recipes.matchFor('spinach-egg-omelette')!;

    final added = await recipes.addMissingToShopping(omelette);

    expect(added, 1);
    expect(shopping.received.single.name, 'Eggs');
    expect(shopping.received.single.amountLabel, '1');
    expect(shopping.received.single.recipeTitle, 'Spinach & Egg Omelette');
  });
}
