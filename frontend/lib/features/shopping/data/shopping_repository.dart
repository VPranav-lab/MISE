import '../../household/models/household_user.dart';
import '../../recipes/data/shopping_handoff.dart';
import '../models/shopping_item.dart';

/// The role of the person acting on the list of the active workspace.
enum ShoppingRole {
  /// Personal Use: the owner does everything, without the CLAIMED step.
  personal,
  member,
  admin;

  bool get inHousehold => this != personal;
}

/// Who is acting. Every write receives it so the repository can refuse
/// what the role does not allow, as the backend will (handover: never
/// protect an action only by hiding a button).
class ShoppingActor {
  const ShoppingActor(this.user, this.role);

  final HouseholdUser user;
  final ShoppingRole role;

  bool get isAdmin => role == ShoppingRole.admin;
}

/// Why a shopping action was refused, with the message shown to the user.
enum ShoppingError {
  itemNotFound('This item is no longer on the list.'),
  invalidName('Enter an item name (150 characters max).'),
  invalidQuantity('Enter a quantity greater than 0.'),
  notesTooLong('Notes are limited to 500 characters.'),
  monthlyFieldsRequired('Choose a month and a priority.'),
  householdOnly('Claiming and assigning buyers exist only in a household.'),
  notAdmin('Only the household admin can do this.'),
  notTheBuyer('Only the assigned buyer can mark this item bought.'),
  notAllowed('You cannot change an item added by someone else.'),
  wrongStatus('This item has already moved to another step.');

  const ShoppingError(this.message);

  final String message;
}

class ShoppingException implements Exception {
  const ShoppingException(this.error);

  final ShoppingError error;

  @override
  String toString() => 'ShoppingException(${error.name})';
}

/// Quick list and Monthly plans of one workspace.
///
/// Screens only know this interface. It is implemented on the device for
/// now ([LocalShoppingRepository]); an API implementation will replace it
/// when the backend exposes the shopping endpoints.
abstract interface class ShoppingRepository {
  /// Every item of the workspace, both lists and all months.
  Future<List<ShoppingItem>> list(ShoppingActor actor);

  /// Adds a TO_BUY item (Quick form or Monthly form).
  Future<ShoppingItem> add(ShoppingActor actor, ShoppingItemDraft draft);

  /// Edits name, quantity, unit, notes or priority while not yet bought.
  /// Allowed to the contributor and to the Admin.
  Future<ShoppingItem> update(
    ShoppingActor actor,
    String id,
    ShoppingItemDraft draft,
  );

  /// Removes an item not yet bought (contributor or Admin).
  Future<void> delete(ShoppingActor actor, String id);

  /// "I'll buy this": TO_BUY → CLAIMED by the actor (household only).
  Future<ShoppingItem> claim(ShoppingActor actor, String id);

  /// Admin "Assign buyer": TO_BUY or CLAIMED → CLAIMED by [buyer].
  Future<ShoppingItem> assign(
    ShoppingActor actor,
    String id,
    HouseholdUser buyer,
  );

  /// Gives a claimed item back: CLAIMED → TO_BUY (the buyer or the Admin).
  Future<ShoppingItem> release(ShoppingActor actor, String id);

  /// "Mark bought": CLAIMED → PURCHASED_AWAITING_PANTRY by the assigned
  /// buyer, or TO_BUY → PURCHASED_AWAITING_PANTRY in Personal Use.
  /// Never changes the Pantry.
  Future<ShoppingItem> markBought(ShoppingActor actor, String id);

  /// Records that the purchase was saved to the Pantry as
  /// [pantryItemId]: PURCHASED_AWAITING_PANTRY → RESTOCKED. Calling it
  /// again on a restocked item returns it unchanged (safe retry).
  Future<ShoppingItem> markRestocked(
    ShoppingActor actor,
    String id,
    String pantryItemId,
  );

  /// Recipe hand-off: adds the missing ingredients to the Quick list,
  /// skipping names already pending there. Returns how many were added.
  Future<int> addFromRecipe(ShoppingActor actor, List<MissingIngredient> items);
}
