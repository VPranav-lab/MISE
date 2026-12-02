import '../../household/models/household_user.dart';
import '../../pantry/models/pantry_item.dart';
import 'plan_month.dart';

/// Which list the item belongs to (backend `active_list`).
enum ShoppingListType {
  quick('Quick Shopping'),
  monthly('Monthly Plan');

  const ShoppingListType(this.label);

  final String label;
}

/// Shopping lifecycle (backend `shopping_items.status`):
///
/// TO_BUY → CLAIMED (I'll buy this / Admin assigns a buyer)
///        → PURCHASED_AWAITING_PANTRY (Mark bought — Pantry unchanged)
///        → RESTOCKED (Add details & save to Pantry — done once).
///
/// In Personal Use the CLAIMED step is skipped: the owner marks an item
/// bought directly from TO_BUY (same state machine, one shortcut).
enum ShoppingStatus { toBuy, claimed, purchasedAwaitingPantry, restocked }

/// Monthly plan priority (backend `monthly_plan_items.priority`).
enum ShoppingPriority {
  essential('Essential'),
  optional('Optional');

  const ShoppingPriority(this.label);

  final String label;
}

/// Where the item came from (backend `source`, the values used in D3).
enum ShoppingSource { manual, recipe }

/// What the user types in the Quick (UI-06A) or Monthly (UI-07A) form.
class ShoppingItemDraft {
  const ShoppingItemDraft({
    required this.name,
    required this.quantity,
    required this.unit,
    this.notes,
    this.list = ShoppingListType.quick,
    this.month,
    this.priority,
  });

  final String name;

  /// Kept as typed: 0.5 Kg stays 0.5 Kg (handover p. 12).
  final double quantity;
  final PantryUnit unit;
  final String? notes;
  final ShoppingListType list;

  /// Monthly items only.
  final PlanMonth? month;
  final ShoppingPriority? priority;
}

/// One item of the Quick list or of a Monthly plan.
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.list,
    required this.status,
    required this.source,
    required this.addedBy,
    required this.createdAt,
    this.notes,
    this.month,
    this.priority,
    this.recipeTitle,
    this.assignedTo,
    this.claimedAt,
    this.purchasedAt,
    this.restockedAt,
    this.restockedPantryItemId,
  });

  factory ShoppingItem.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) =>
        json[key] == null ? null : DateTime.parse(json[key] as String);
    HouseholdUser? user(String key) => json[key] == null
        ? null
        : HouseholdUser.fromJson(json[key] as Map<String, dynamic>);
    return ShoppingItem(
      id: json['id'] as String,
      name: json['name'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      unit: PantryUnit.values.byName(json['unit'] as String),
      notes: json['notes'] as String?,
      list: ShoppingListType.values.byName(json['list'] as String),
      month: json['month'] == null
          ? null
          : PlanMonth.parse(json['month'] as String),
      priority: json['priority'] == null
          ? null
          : ShoppingPriority.values.byName(json['priority'] as String),
      status: ShoppingStatus.values.byName(json['status'] as String),
      source: ShoppingSource.values.byName(json['source'] as String),
      recipeTitle: json['recipeTitle'] as String?,
      addedBy: user('addedBy')!,
      assignedTo: user('assignedTo'),
      createdAt: date('createdAt')!,
      claimedAt: date('claimedAt'),
      purchasedAt: date('purchasedAt'),
      restockedAt: date('restockedAt'),
      restockedPantryItemId: json['restockedPantryItemId'] as String?,
    );
  }

  final String id;
  final String name;
  final double quantity;
  final PantryUnit unit;
  final String? notes;
  final ShoppingListType list;
  final PlanMonth? month;
  final ShoppingPriority? priority;
  final ShoppingStatus status;
  final ShoppingSource source;

  /// "for Creamy Spinach Pasta" when sent from a recipe.
  final String? recipeTitle;

  /// Contributor shown on the card ("Added by Kane").
  final HouseholdUser addedBy;

  /// Buyer: who claimed it or was assigned by the Admin.
  final HouseholdUser? assignedTo;
  final DateTime createdAt;
  final DateTime? claimedAt;
  final DateTime? purchasedAt;
  final DateTime? restockedAt;

  /// Pantry line created by the restock; set once, so a retry never adds
  /// the same purchase twice.
  final String? restockedPantryItemId;

  /// Still on the list (not yet saved to the Pantry).
  bool get isPending => status != ShoppingStatus.restocked;
  bool get isUnassigned => status == ShoppingStatus.toBuy;

  ShoppingItem copyWith({
    String? name,
    double? quantity,
    PantryUnit? unit,
    String? Function()? notes,
    ShoppingPriority? priority,
    ShoppingStatus? status,
    HouseholdUser? Function()? assignedTo,
    DateTime? Function()? claimedAt,
    DateTime? purchasedAt,
    DateTime? restockedAt,
    String? restockedPantryItemId,
  }) => ShoppingItem(
    id: id,
    name: name ?? this.name,
    quantity: quantity ?? this.quantity,
    unit: unit ?? this.unit,
    // A function lets callers set a nullable field back to null.
    notes: notes == null ? this.notes : notes(),
    list: list,
    month: month,
    priority: priority ?? this.priority,
    status: status ?? this.status,
    source: source,
    recipeTitle: recipeTitle,
    addedBy: addedBy,
    assignedTo: assignedTo == null ? this.assignedTo : assignedTo(),
    createdAt: createdAt,
    claimedAt: claimedAt == null ? this.claimedAt : claimedAt(),
    purchasedAt: purchasedAt ?? this.purchasedAt,
    restockedAt: restockedAt ?? this.restockedAt,
    restockedPantryItemId: restockedPantryItemId ?? this.restockedPantryItemId,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'quantity': quantity,
    'unit': unit.name,
    'notes': notes,
    'list': list.name,
    'month': month?.key,
    'priority': priority?.name,
    'status': status.name,
    'source': source.name,
    'recipeTitle': recipeTitle,
    'addedBy': addedBy.toJson(),
    'assignedTo': assignedTo?.toJson(),
    'createdAt': createdAt.toIso8601String(),
    'claimedAt': claimedAt?.toIso8601String(),
    'purchasedAt': purchasedAt?.toIso8601String(),
    'restockedAt': restockedAt?.toIso8601String(),
    'restockedPantryItemId': restockedPantryItemId,
  };
}
