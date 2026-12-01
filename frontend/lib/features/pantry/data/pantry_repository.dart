import '../models/pantry_item.dart';

/// Result of adding food: the stored item, and whether it was merged into
/// an existing line instead of creating a new one.
class AddResult {
  const AddResult(this.item, {required this.merged});

  final PantryItem item;
  final bool merged;
}

/// Pantry data of the active workspace.
///
/// Screens only know this interface. Today it is implemented on the device
/// ([LocalPantryRepository]); when the backend exposes pantry endpoints, an
/// API implementation replaces it without changing any screen.
abstract interface class PantryRepository {
  Future<List<PantryItem>> list();

  /// Adds food. The same product (name, unit, storage and expiry day)
  /// increases the existing quantity instead of creating a duplicate line;
  /// a different expiry date is a different lot and stays separate.
  Future<AddResult> add(PantryItemDraft draft);

  /// Sets the quantity (never below 0).
  Future<PantryItem> updateQuantity(String id, double quantity);

  Future<void> delete(String id);
}
