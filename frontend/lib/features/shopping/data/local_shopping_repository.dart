import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../household/data/local_household_repository.dart';
import '../../household/models/household_user.dart';
import '../../pantry/models/pantry_item.dart';
import '../../recipes/data/shopping_handoff.dart';
import '../models/plan_month.dart';
import '../models/shopping_item.dart';
import 'recipe_amount.dart';
import 'shopping_repository.dart';

/// Shopping lists stored on the device, one document per workspace, until
/// the backend exposes the shopping endpoints.
///
/// It applies the same rules as the future API (lifecycle and roles), so
/// the screens behave the same when the API implementation replaces it.
class LocalShoppingRepository implements ShoppingRepository {
  LocalShoppingRepository({
    required this._prefs,
    required String workspaceId,
    DateTime Function()? clock,
  }) : _workspaceId = workspaceId,
       _key = 'mise.shopping.v1.$workspaceId',
       _clock = clock ?? DateTime.now;

  final SharedPreferencesAsync _prefs;
  final String _workspaceId;
  final String _key;
  final DateTime Function() _clock;

  /// Same limits as the backend columns.
  static const maxNameLength = 150;
  static const maxNotesLength = 500;

  /// Read-modify-write steps run one after the other, so two quick taps
  /// never overwrite each other's changes.
  Future<void> _queue = Future.value();

  // ---------------------------------------------------------------------
  // Reads

  @override
  Future<List<ShoppingItem>> list(ShoppingActor actor) =>
      _serial(actor, (db) => List.unmodifiable(db.items));

  // ---------------------------------------------------------------------
  // Writes

  @override
  Future<ShoppingItem> add(ShoppingActor actor, ShoppingItemDraft draft) =>
      _serial(actor, (db) {
        final fields = _validate(draft);
        final item = ShoppingItem(
          id: db.newId(),
          name: fields.name,
          quantity: draft.quantity,
          unit: draft.unit,
          notes: fields.notes,
          list: draft.list,
          month: fields.month,
          priority: fields.priority,
          status: ShoppingStatus.toBuy,
          source: ShoppingSource.manual,
          addedBy: actor.user,
          createdAt: _clock(),
        );
        db.items.add(item);
        return item;
      });

  @override
  Future<ShoppingItem> update(
    ShoppingActor actor,
    String id,
    ShoppingItemDraft draft,
  ) => _serial(actor, (db) {
    final item = db.find(id);
    _checkCanEdit(actor, item);
    final fields = _validate(
      // The list and the month of an existing item do not change.
      ShoppingItemDraft(
        name: draft.name,
        quantity: draft.quantity,
        unit: draft.unit,
        notes: draft.notes,
        list: item.list,
        month: item.month,
        priority: draft.priority ?? item.priority,
      ),
    );
    return db.replace(
      item.copyWith(
        name: fields.name,
        quantity: draft.quantity,
        unit: draft.unit,
        notes: () => fields.notes,
        priority: fields.priority,
      ),
    );
  });

  @override
  Future<void> delete(ShoppingActor actor, String id) => _serial(actor, (db) {
    final item = db.find(id);
    _checkCanEdit(actor, item);
    db.items.removeWhere((i) => i.id == id);
  });

  @override
  Future<ShoppingItem> claim(ShoppingActor actor, String id) =>
      _serial(actor, (db) {
        _checkHousehold(actor);
        final item = db.find(id);
        _checkStatus(item, {ShoppingStatus.toBuy});
        return db.replace(
          item.copyWith(
            status: ShoppingStatus.claimed,
            assignedTo: () => actor.user,
            claimedAt: _clock,
          ),
        );
      });

  @override
  Future<ShoppingItem> assign(
    ShoppingActor actor,
    String id,
    HouseholdUser buyer,
  ) => _serial(actor, (db) {
    _checkHousehold(actor);
    if (!actor.isAdmin) throw const ShoppingException(ShoppingError.notAdmin);
    final item = db.find(id);
    _checkStatus(item, {ShoppingStatus.toBuy, ShoppingStatus.claimed});
    return db.replace(
      item.copyWith(
        status: ShoppingStatus.claimed,
        assignedTo: () => buyer,
        claimedAt: _clock,
      ),
    );
  });

  @override
  Future<ShoppingItem> release(ShoppingActor actor, String id) =>
      _serial(actor, (db) {
        _checkHousehold(actor);
        final item = db.find(id);
        _checkStatus(item, {ShoppingStatus.claimed});
        if (!actor.isAdmin && item.assignedTo?.id != actor.user.id) {
          throw const ShoppingException(ShoppingError.notTheBuyer);
        }
        return db.replace(
          item.copyWith(
            status: ShoppingStatus.toBuy,
            assignedTo: () => null,
            claimedAt: () => null,
          ),
        );
      });

  @override
  Future<ShoppingItem> markBought(ShoppingActor actor, String id) =>
      _serial(actor, (db) {
        final item = db.find(id);
        if (actor.role.inHousehold) {
          _checkStatus(item, {ShoppingStatus.claimed});
          if (item.assignedTo?.id != actor.user.id) {
            throw const ShoppingException(ShoppingError.notTheBuyer);
          }
        } else {
          // Personal shortcut: no CLAIMED step.
          _checkStatus(item, {ShoppingStatus.toBuy, ShoppingStatus.claimed});
        }
        return db.replace(
          item.copyWith(
            status: ShoppingStatus.purchasedAwaitingPantry,
            assignedTo: () => item.assignedTo ?? actor.user,
            purchasedAt: _clock(),
          ),
        );
      });

  @override
  Future<ShoppingItem> markRestocked(
    ShoppingActor actor,
    String id,
    String pantryItemId,
  ) => _serial(actor, (db) {
    final item = db.find(id);
    // Already done (a retry after a lost answer): nothing changes.
    if (item.status == ShoppingStatus.restocked) return item;
    _checkStatus(item, {ShoppingStatus.purchasedAwaitingPantry});
    return db.replace(
      item.copyWith(
        status: ShoppingStatus.restocked,
        restockedAt: _clock(),
        restockedPantryItemId: pantryItemId,
      ),
    );
  });

  @override
  Future<int> addFromRecipe(
    ShoppingActor actor,
    List<MissingIngredient> items,
  ) => _serial(actor, (db) {
    final pending = {
      for (final i in db.items)
        if (i.list == ShoppingListType.quick && i.isPending)
          i.name.trim().toLowerCase(),
    };
    var added = 0;
    for (final ingredient in items) {
      // `Set.add` returns false for a name already listed (or repeated
      // in the same hand-off).
      if (!pending.add(ingredient.name.trim().toLowerCase())) continue;
      final amount = parseRecipeAmount(ingredient.amountLabel);
      db.items.add(
        ShoppingItem(
          id: db.newId(),
          name: ingredient.name.trim(),
          quantity: amount?.quantity ?? 1,
          unit: amount?.unit ?? PantryUnit.pieces,
          // Kept visible when no exact conversion exists.
          notes: amount == null
              ? 'Recipe needs ${ingredient.amountLabel}'
              : null,
          list: ShoppingListType.quick,
          status: ShoppingStatus.toBuy,
          source: ShoppingSource.recipe,
          recipeTitle: ingredient.recipeTitle,
          addedBy: actor.user,
          createdAt: _clock(),
        ),
      );
      added++;
    }
    return added;
  });

  // ---------------------------------------------------------------------
  // Rules

  ({String name, String? notes, PlanMonth? month, ShoppingPriority? priority})
  _validate(ShoppingItemDraft draft) {
    final name = draft.name.trim();
    if (name.isEmpty || name.length > maxNameLength) {
      throw const ShoppingException(ShoppingError.invalidName);
    }
    if (!draft.quantity.isFinite || draft.quantity <= 0) {
      throw const ShoppingException(ShoppingError.invalidQuantity);
    }
    final notes = draft.notes?.trim();
    if ((notes?.length ?? 0) > maxNotesLength) {
      throw const ShoppingException(ShoppingError.notesTooLong);
    }
    final monthly = draft.list == ShoppingListType.monthly;
    if (monthly && (draft.month == null || draft.priority == null)) {
      throw const ShoppingException(ShoppingError.monthlyFieldsRequired);
    }
    return (
      name: name,
      notes: (notes == null || notes.isEmpty) ? null : notes,
      month: monthly ? draft.month : null,
      priority: monthly ? draft.priority : null,
    );
  }

  static void _checkHousehold(ShoppingActor actor) {
    if (!actor.role.inHousehold) {
      throw const ShoppingException(ShoppingError.householdOnly);
    }
  }

  static void _checkStatus(ShoppingItem item, Set<ShoppingStatus> allowed) {
    if (!allowed.contains(item.status)) {
      throw const ShoppingException(ShoppingError.wrongStatus);
    }
  }

  /// Editing and deleting: only before purchase, by the contributor or
  /// the Admin (anyone in Personal Use, where the owner is alone).
  static void _checkCanEdit(ShoppingActor actor, ShoppingItem item) {
    _checkStatus(item, {ShoppingStatus.toBuy, ShoppingStatus.claimed});
    final allowed =
        !actor.role.inHousehold ||
        actor.isAdmin ||
        item.addedBy.id == actor.user.id;
    if (!allowed) throw const ShoppingException(ShoppingError.notAllowed);
  }

  // ---------------------------------------------------------------------
  // Storage

  /// Reads the document, runs [action], saves. Nothing is saved when
  /// [action] throws, so a refused action leaves the data unchanged.
  Future<T> _serial<T>(ShoppingActor actor, T Function(_Db db) action) {
    final result = _queue.then((_) async {
      final raw = await _prefs.getString(_key);
      final db = raw == null
          ? _seed(actor)
          : _Db.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final value = action(db);
      await _prefs.setString(_key, jsonEncode(db.toJson()));
      return value;
    });
    // The next step waits for this one, even if it failed.
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// First use of this workspace: the D2 examples (Bread 0.5 Kg, Milk;
  /// Monthly Bread Essential and Onions Optional), so every section of the
  /// screens can be shown in the demo.
  _Db _seed(ShoppingActor actor) {
    final db = _Db(items: [], nextId: 1);
    final now = _clock();
    final thisMonth = PlanMonth.of(now);
    // In the demo household, Bread was added by its Admin, Kane.
    final kane = _workspaceId == LocalHouseholdRepository.demoWorkspaceId
        ? LocalHouseholdRepository.demoUsers.first
        : actor.user;
    ShoppingItem item(
      String name,
      double quantity,
      PantryUnit unit, {
      HouseholdUser? addedBy,
      PlanMonth? month,
      ShoppingPriority? priority,
    }) => ShoppingItem(
      id: db.newId(),
      name: name,
      quantity: quantity,
      unit: unit,
      list: month == null ? ShoppingListType.quick : ShoppingListType.monthly,
      month: month,
      priority: priority,
      status: ShoppingStatus.toBuy,
      source: ShoppingSource.manual,
      addedBy: addedBy ?? actor.user,
      createdAt: now,
    );
    db.items.addAll([
      item('Bread', 0.5, PantryUnit.kg, addedBy: kane),
      item('Milk', 2, PantryUnit.liters),
      for (final month in [thisMonth, thisMonth.next]) ...[
        item(
          'Bread',
          0.5,
          PantryUnit.kg,
          month: month,
          priority: ShoppingPriority.essential,
        ),
        item(
          'Onions',
          3,
          PantryUnit.kg,
          month: month,
          priority: ShoppingPriority.optional,
        ),
      ],
    ]);
    return db;
  }
}

/// The stored document of one workspace.
class _Db {
  _Db({required this.items, required this.nextId});

  factory _Db.fromJson(Map<String, dynamic> json) => _Db(
    items: [
      for (final item in json['items'] as List<dynamic>)
        ShoppingItem.fromJson(item as Map<String, dynamic>),
    ],
    nextId: json['nextId'] as int,
  );

  final List<ShoppingItem> items;
  int nextId;

  String newId() => 's${nextId++}';

  ShoppingItem find(String id) {
    for (final item in items) {
      if (item.id == id) return item;
    }
    throw const ShoppingException(ShoppingError.itemNotFound);
  }

  ShoppingItem replace(ShoppingItem updated) {
    items[items.indexWhere((i) => i.id == updated.id)] = updated;
    return updated;
  }

  Map<String, dynamic> toJson() => {
    'items': [for (final i in items) i.toJson()],
    'nextId': nextId,
  };
}
