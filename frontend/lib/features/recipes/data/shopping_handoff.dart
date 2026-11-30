import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// An ingredient sent from a recipe to the Quick Shopping list.
class MissingIngredient {
  const MissingIngredient({
    required this.name,
    required this.amountLabel,
    required this.recipeTitle,
  });

  factory MissingIngredient.fromJson(Map<String, dynamic> json) =>
      MissingIngredient(
        name: json['name'] as String,
        amountLabel: json['amountLabel'] as String,
        recipeTitle: json['recipeTitle'] as String,
      );

  final String name;
  final String amountLabel;

  /// Shown on the shopping item: "for Creamy Spinach Pasta".
  final String recipeTitle;

  Map<String, dynamic> toJson() => {
    'name': name,
    'amountLabel': amountLabel,
    'recipeTitle': recipeTitle,
  };
}

/// Hand-off from Recipes (Frontend A) to the shopping list (Frontend B).
///
/// Contract: items already waiting on the list are not added twice
/// (handover p. 9, "prevent duplicate missing-item handoffs"). Returns how
/// many items were actually added.
abstract interface class ShoppingHandoff {
  Future<int> addMissing(List<MissingIngredient> items);
}

/// Temporary implementation until Frontend B's Quick Shopping exists:
/// keeps the pending items on the device, per workspace.
class LocalShoppingHandoff implements ShoppingHandoff {
  LocalShoppingHandoff({required this._prefs, required String workspaceId})
    : _key = 'mise.shopping.fromRecipes.$workspaceId';

  final SharedPreferencesAsync _prefs;
  final String _key;

  Future<List<MissingIngredient>> pending() async {
    final raw = await _prefs.getString(_key);
    if (raw == null) return [];
    return [
      for (final item in jsonDecode(raw) as List<dynamic>)
        MissingIngredient.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<int> addMissing(List<MissingIngredient> items) async {
    final current = await pending();
    final names = {for (final i in current) i.name.toLowerCase()};
    final added = <MissingIngredient>[];
    for (final item in items) {
      if (names.add(item.name.toLowerCase())) added.add(item);
    }
    if (added.isNotEmpty) {
      await _prefs.setString(
        _key,
        jsonEncode([
          for (final i in [...current, ...added]) i.toJson(),
        ]),
      );
    }
    return added.length;
  }
}
