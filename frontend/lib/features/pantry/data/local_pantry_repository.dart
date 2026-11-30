import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/pantry_item.dart';
import 'pantry_repository.dart';

/// Pantry stored on the device, one list per workspace, so personal and
/// household data never mix. Survives tab switches and app restarts
/// (D3 requirement), until the backend pantry API is available.
class LocalPantryRepository implements PantryRepository {
  LocalPantryRepository({
    required this._prefs,
    required String workspaceId,
    DateTime Function()? clock,
  }) : _key = 'mise.pantry.$workspaceId',
       _clock = clock ?? DateTime.now;

  final SharedPreferencesAsync _prefs;
  final String _key;
  final DateTime Function() _clock;

  @override
  Future<List<PantryItem>> list() async {
    final raw = await _prefs.getString(_key);
    if (raw == null) {
      // First launch for this workspace: start from the D2 demo pantry.
      final seed = demoPantry(_clock());
      await _save(seed);
      return seed;
    }
    final json = jsonDecode(raw) as List<dynamic>;
    return [
      for (final item in json)
        PantryItem.fromJson(item as Map<String, dynamic>),
    ];
  }

  @override
  Future<AddResult> add(PantryItemDraft draft) async {
    final items = await list();
    final index = items.indexWhere((i) => _sameLot(i, draft));
    if (index >= 0) {
      final merged = items[index].copyWith(
        quantity: items[index].quantity + draft.quantity,
      );
      items[index] = merged;
      await _save(items);
      return AddResult(merged, merged: true);
    }
    final item = draft.toItem(_newId());
    await _save([...items, item]);
    return AddResult(item, merged: false);
  }

  @override
  Future<PantryItem> updateQuantity(String id, double quantity) async {
    final items = await list();
    final index = items.indexWhere((i) => i.id == id);
    if (index < 0) throw StateError('Pantry item $id not found');
    final updated = items[index].copyWith(
      quantity: quantity < 0 ? 0 : quantity,
    );
    items[index] = updated;
    await _save(items);
    return updated;
  }

  @override
  Future<void> delete(String id) async {
    final items = await list();
    await _save(items.where((i) => i.id != id).toList());
  }

  bool _sameLot(PantryItem item, PantryItemDraft draft) =>
      item.name.toLowerCase() == draft.name.trim().toLowerCase() &&
      item.unit == draft.unit &&
      item.storage == draft.storage &&
      _sameDay(item.expiryDate, draft.expiryDate);

  static bool _sameDay(DateTime? a, DateTime? b) =>
      (a == null && b == null) ||
      (a != null &&
          b != null &&
          a.year == b.year &&
          a.month == b.month &&
          a.day == b.day);

  String _newId() => _clock().microsecondsSinceEpoch.toString();

  Future<void> _save(List<PantryItem> items) =>
      _prefs.setString(_key, jsonEncode([for (final i in items) i.toJson()]));
}

/// D2 sample pantry, with dates relative to [today] so the demo always
/// shows each status. Spinach is included so the recipe suggestions and
/// the Home alerts match the pantry (a known D2 inconsistency).
List<PantryItem> demoPantry(DateTime today) {
  DateTime inDays(int d) => DateTime(today.year, today.month, today.day + d);
  return [
    PantryItem(
      id: 'demo-eggs',
      name: 'Eggs',
      quantity: 2,
      unit: PantryUnit.pieces,
      storage: StorageLocation.fridge,
      minStock: 3,
      expiryDate: inDays(5),
    ),
    PantryItem(
      id: 'demo-milk',
      name: 'Milk',
      quantity: 2,
      unit: PantryUnit.liters,
      storage: StorageLocation.fridge,
      minStock: 1,
      expiryDate: inDays(2),
    ),
    PantryItem(
      id: 'demo-spinach',
      name: 'Spinach',
      quantity: 1,
      unit: PantryUnit.packs,
      storage: StorageLocation.fridge,
      expiryDate: inDays(1),
    ),
    PantryItem(
      id: 'demo-rice',
      name: 'Rice',
      quantity: 4,
      unit: PantryUnit.kg,
      storage: StorageLocation.cupboard,
      minStock: 2,
      expiryDate: inDays(60),
    ),
    PantryItem(
      id: 'demo-tomatoes',
      name: 'Tomatoes',
      quantity: 5,
      unit: PantryUnit.pieces,
      storage: StorageLocation.cupboard,
      expiryDate: inDays(6),
    ),
  ];
}
