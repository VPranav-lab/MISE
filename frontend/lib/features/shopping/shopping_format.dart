import '../../widgets/atoms/quantity_stepper.dart';
import '../household/models/household_user.dart';
import '../pantry/models/pantry_item.dart';
import 'models/shopping_item.dart';

/// "0.5 Kg", "2 L", "1 pack", "3 pieces": the amount shown on a card.
/// Fractions are kept as typed (0.5 Kg is never shown as 1).
String shoppingAmountLabel(double quantity, PantryUnit unit) {
  final n = QuantityStepper.format(quantity);
  final one = quantity == 1;
  return switch (unit) {
    PantryUnit.pieces => one ? '1 piece' : '$n pieces',
    PantryUnit.packs => one ? '1 pack' : '$n packs',
    PantryUnit.kg => '$n Kg',
    PantryUnit.liters => '$n L',
  };
}

/// "You" for the signed-in user, otherwise the first name.
String personName(HouseholdUser user, String meId) =>
    user.id == meId ? 'You' : user.firstName;

/// Second line of a card: "0.5 Kg · Added by Kane",
/// "200 g · For Creamy Spinach Pasta". In Personal Use there is no one
/// else, so the contributor is left out.
String shoppingDetailsLine(
  ShoppingItem item, {
  required String meId,
  required bool personal,
}) {
  final amount = shoppingAmountLabel(item.quantity, item.unit);
  if (item.recipeTitle != null) return '$amount · For ${item.recipeTitle}';
  if (personal) return amount;
  final who = item.addedBy.id == meId ? 'you' : item.addedBy.firstName;
  return '$amount · Added by $who';
}

/// Green status line: "Buyer: You", "Purchased by Alex"; null when the
/// item is still unassigned.
String? shoppingBuyerLine(ShoppingItem item, {required String meId}) {
  final buyer = item.assignedTo;
  return switch (item.status) {
    ShoppingStatus.claimed when buyer != null =>
      'Buyer: ${personName(buyer, meId)}',
    ShoppingStatus.purchasedAwaitingPantry when buyer != null =>
      'Purchased by ${buyer.id == meId ? 'you' : buyer.firstName}',
    _ => null,
  };
}
