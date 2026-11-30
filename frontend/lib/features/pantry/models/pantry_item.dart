/// Units offered by Add Food (UI-02).
enum PantryUnit {
  pieces('Pieces', ''),
  kg('Kg', 'Kg'),
  liters('Liters', 'L'),
  packs('Packs', 'packs');

  const PantryUnit(this.label, this.shortLabel);

  /// Shown on the unit chips.
  final String label;

  /// Appended to amounts ("2Kg", "1 L"); empty for pieces.
  final String shortLabel;
}

/// Where the item is stored (UI-02).
enum StorageLocation {
  fridge('Fridge'),
  cupboard('Cupboard'),
  freezer('Freezer');

  const StorageLocation(this.label);

  final String label;
}

/// One food item of the active workspace's pantry.
class PantryItem {
  const PantryItem({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.storage,
    this.expiryDate,
    this.minStock,
    this.barcode,
  });

  factory PantryItem.fromJson(Map<String, dynamic> json) => PantryItem(
    id: json['id'] as String,
    name: json['name'] as String,
    quantity: (json['quantity'] as num).toDouble(),
    unit: PantryUnit.values.byName(json['unit'] as String),
    storage: StorageLocation.values.byName(json['storage'] as String),
    expiryDate: json['expiryDate'] == null
        ? null
        : DateTime.parse(json['expiryDate'] as String),
    minStock: (json['minStock'] as num?)?.toDouble(),
    barcode: json['barcode'] as String?,
  );

  final String id;
  final String name;

  /// Never negative; fractions are kept (0.5 Kg stays 0.5).
  final double quantity;
  final PantryUnit unit;
  final StorageLocation storage;

  /// The date printed on the package, entered by the user. A barcode never
  /// gives it (handover p. 7). Only the date part is meaningful.
  final DateTime? expiryDate;

  /// Below this quantity the item is "Low stock". Null = no threshold.
  final double? minStock;

  /// Scanned product code, if the item was added with the camera.
  final String? barcode;

  PantryItem copyWith({double? quantity}) => PantryItem(
    id: id,
    name: name,
    quantity: quantity ?? this.quantity,
    unit: unit,
    storage: storage,
    expiryDate: expiryDate,
    minStock: minStock,
    barcode: barcode,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'quantity': quantity,
    'unit': unit.name,
    'storage': storage.name,
    // Stored as YYYY-MM-DD: an expiry is a calendar day, not an instant.
    'expiryDate': expiryDate?.toIso8601String().substring(0, 10),
    'minStock': minStock,
    'barcode': barcode,
  };
}

/// What Add Food sends to create an item (no id yet).
class PantryItemDraft {
  const PantryItemDraft({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.storage,
    this.expiryDate,
    this.minStock,
    this.barcode,
  });

  final String name;
  final double quantity;
  final PantryUnit unit;
  final StorageLocation storage;
  final DateTime? expiryDate;
  final double? minStock;
  final String? barcode;

  PantryItem toItem(String id) => PantryItem(
    id: id,
    name: name.trim(),
    quantity: quantity,
    unit: unit,
    storage: storage,
    expiryDate: expiryDate,
    minStock: minStock,
    barcode: barcode,
  );
}
