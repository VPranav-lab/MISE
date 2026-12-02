import '../../pantry/models/pantry_item.dart';

/// An amount expressed in one of the four shopping/pantry units.
typedef RecipeAmount = ({double quantity, PantryUnit unit});

final _amount = RegExp(r'^\s*(\d+(?:[.,]\d+)?)\s*(.*?)\s*$');

/// Reads a recipe amount label ("200 g", "1 L", "2 pieces", "0.5 Kg") as a
/// quantity in a shopping unit.
///
/// Only exact conversions are made (g → Kg, ml → L). Kitchen measures with
/// no reliable weight ("2 cloves", "1 tablespoon", "4 slices") return null:
/// the caller keeps the original label instead of inventing a quantity
/// (handover p. 12: no collapsing without conversion data).
RecipeAmount? parseRecipeAmount(String label) {
  final match = _amount.firstMatch(label);
  if (match == null) return null;
  final value = double.parse(match.group(1)!.replaceAll(',', '.'));
  if (value <= 0) return null;
  return switch (match.group(2)!.toLowerCase()) {
    '' ||
    'piece' ||
    'pieces' ||
    'pc' ||
    'pcs' => (quantity: value, unit: PantryUnit.pieces),
    'kg' => (quantity: value, unit: PantryUnit.kg),
    'g' => (quantity: value / 1000, unit: PantryUnit.kg),
    'l' ||
    'liter' ||
    'liters' ||
    'litre' ||
    'litres' => (quantity: value, unit: PantryUnit.liters),
    'ml' => (quantity: value / 1000, unit: PantryUnit.liters),
    'pack' || 'packs' => (quantity: value, unit: PantryUnit.packs),
    _ => null,
  };
}
