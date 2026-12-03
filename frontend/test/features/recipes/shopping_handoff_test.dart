import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/recipes/data/shopping_handoff.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _garlic = MissingIngredient(
  name: 'Garlic',
  amountLabel: '2 cloves',
  recipeTitle: 'Creamy Spinach Pasta',
);
const _pasta = MissingIngredient(
  name: 'Pasta',
  amountLabel: '1 pack',
  recipeTitle: 'Creamy Spinach Pasta',
);

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  LocalShoppingHandoff handoff([String ws = '1']) =>
      LocalShoppingHandoff(prefs: SharedPreferencesAsync(), workspaceId: ws);

  test('adds missing items once, even when sent twice', () async {
    expect(await handoff().addMissing([_garlic, _pasta]), 2);
    expect(await handoff().addMissing([_garlic]), 0);
    expect(await handoff().pending(), hasLength(2));
  });

  test('duplicates are detected case-insensitively', () async {
    await handoff().addMissing([_garlic]);
    final lower = MissingIngredient(
      name: 'garlic',
      amountLabel: '1 clove',
      recipeTitle: 'Other',
    );
    expect(await handoff().addMissing([lower]), 0);
  });

  test('each workspace has its own list', () async {
    await handoff('personal').addMissing([_garlic]);
    expect(await handoff('household').pending(), isEmpty);
  });
}
