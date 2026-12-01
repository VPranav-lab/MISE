import '../models/pantry_item.dart';

/// What a barcode tells about a packaged product.
///
/// There is deliberately no expiry date: a barcode identifies a product,
/// not this particular package, so the user always reads the date on the
/// package (D1 FR5, handover p. 7).
class ProductInfo {
  const ProductInfo({
    required this.barcode,
    required this.name,
    this.packageSize,
    this.unit = PantryUnit.pieces,
    this.storage = StorageLocation.cupboard,
  });

  final String barcode;
  final String name;

  /// "1L", "500 g"... shown in the "Product found!" summary.
  final String? packageSize;

  /// Suggested unit and storage, editable in the form.
  final PantryUnit unit;
  final StorageLocation storage;
}

/// Finds product details from a scanned barcode.
abstract interface class ProductLookup {
  /// Returns null when the code is unknown: the user enters it by hand.
  Future<ProductInfo?> find(String barcode);
}

/// Small built-in catalogue used until the backend lookup endpoint exists.
/// Contains the D2 demo products and a few common groceries.
class LocalProductLookup implements ProductLookup {
  const LocalProductLookup();

  static const _catalogue = <ProductInfo>[
    ProductInfo(
      barcode: '3428270003131',
      name: 'Whole milk',
      packageSize: '1L',
      unit: PantryUnit.liters,
      storage: StorageLocation.fridge,
    ),
    ProductInfo(
      barcode: '5449000131805',
      name: 'Apple juice',
      packageSize: '1L',
      unit: PantryUnit.liters,
      storage: StorageLocation.fridge,
    ),
    ProductInfo(
      barcode: '8076800195057',
      name: 'Spaghetti',
      packageSize: '500 g',
      unit: PantryUnit.packs,
    ),
    ProductInfo(
      barcode: '3017620422003',
      name: 'Hazelnut spread',
      packageSize: '400 g',
      unit: PantryUnit.packs,
    ),
    ProductInfo(
      barcode: '3560070048496',
      name: 'Basmati rice',
      packageSize: '1 kg',
      unit: PantryUnit.kg,
    ),
  ];

  @override
  Future<ProductInfo?> find(String barcode) async {
    final code = barcode.trim();
    for (final product in _catalogue) {
      if (product.barcode == code) return product;
    }
    return null;
  }
}
